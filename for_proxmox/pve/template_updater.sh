#!/usr/bin/env bash
# Node üzerindeki LXC ve VM şablonlarını geçici klonda güncelleyip aynı kimliğe geri paketler.
# Kullanım: template_updater.sh [-y] [--yedek <depo>] [vmid ...]
#   argümansız: node'daki template: 1 olan bütün LXC ve VM şablonları
#   -y: onay istemeden koşar
#   --yedek <depo>: yenilenen şablonu hemen vzdump snapshot ile o depoya yedekler
source "$(dirname "$(readlink -f "$0")")/lib.sh"
set -euo pipefail
need_pve
lock template_updater

LOG_FILE=/var/log/template_updater.log
DOT_RAW="https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master"
EVET=0
YEDEK=""
HEDEFLER=()

while (($#)); do
    case $1 in
        -y) EVET=1 ;;
        --yedek)
            shift
            YEDEK=${1:?--yedek bir depo adı ister}
            ;;
        -h | --help)
            echo "Kullanım: $(basename "$0") [-y] [--yedek <depo>] [vmid ...]"
            exit 0
            ;;
        *) HEDEFLER+=("$1") ;;
    esac
    shift
done

# Node'daki şablonları bul: "lxc:<id>" ya da "qemu:<id>"
sablonlari_bul() {
    local f id
    for f in /etc/pve/local/lxc/*.conf; do
        [[ -f $f ]] || continue
        grep -q '^template: 1$' "$f" || continue
        id=${f##*/}
        echo "lxc:${id%.conf}"
    done
    for f in /etc/pve/local/qemu-server/*.conf; do
        [[ -f $f ]] || continue
        grep -q '^template: 1$' "$f" || continue
        id=${f##*/}
        echo "qemu:${id%.conf}"
    done
}

# Hedef türünü çöz
coz_hedef() {
    local id=$1
    if [[ -f /etc/pve/local/lxc/$id.conf ]] && grep -q '^template: 1$' "/etc/pve/local/lxc/$id.conf"; then
        echo "lxc:$id"
    elif [[ -f /etc/pve/local/qemu-server/$id.conf ]] && grep -q '^template: 1$' "/etc/pve/local/qemu-server/$id.conf"; then
        echo "qemu:$id"
    else
        kotu "şablon $id" "bu node'da şablon (template: 1) değil" >&2
        exit 1
    fi
}

ISLER=()
if ((${#HEDEFLER[@]} == 0)); then
    mapfile -t ISLER < <(sablonlari_bul)
else
    for id in "${HEDEFLER[@]}"; do
        ISLER+=("$(coz_hedef "$id")")
    done
fi

((${#ISLER[@]})) || {
    uyari şablon "bu node'da yenilenecek şablon yok"
    exit 0
}

ETIKET=24
banner "şablon yenileme" "log: $LOG_FILE"
echo
bilgi hedefler "${ISLER[*]}"
[[ -n $YEDEK ]] && bilgi yedek "$YEDEK (vzdump snapshot)"
if ((EVET == 0)); then
    confirm 'Başlansın mı?' || {
        echo
        sonuk iptal "hiçbir şey değişmedi"
        echo

        exit 0
    }
fi

: > "$LOG_FILE"

# Bağlı ZFS klonu varsa eski şablon silinemez: başlamadan dur
bagli_klon_denetle() {
    local id=$1 bagli
    bagli=$(zfs list -H -o name,origin 2> /dev/null | awk -v p="(basevol|base)-${id}-" '$2 ~ p {print $1}') || true
    if [[ -n $bagli ]]; then
        kotu "şablon $id" "bağlı ZFS klonu var, yenilenemez: $bagli" >&2
        return 1
    fi
}

# Drop-in dosyalarını hedef dizine indir/kopyala (ağ olmadan /root/pve/systemd varsa oradan)
dropin_tar_b64() {
    local d
    if [[ -d $PVE_DIZINI/systemd ]]; then
        tar -C "$PVE_DIZINI/systemd" -czf - . | base64 -w0
        return
    fi
    d=$(mktemp -d)
    mkdir -p "$d/docker.service.d" "$d/fail2ban.service.d" "$d/logrotate.service.d"
    curl -4 -fsSL "$DOT_RAW/for_proxmox/for_lxcs/systemd/docker.service.d/10-tailscale-dns.conf" \
        -o "$d/docker.service.d/10-tailscale-dns.conf"
    curl -4 -fsSL "$DOT_RAW/for_proxmox/for_lxcs/systemd/fail2ban.service.d/10-soket.conf" \
        -o "$d/fail2ban.service.d/10-soket.conf"
    curl -4 -fsSL "$DOT_RAW/for_proxmox/for_lxcs/systemd/logrotate.service.d/10-fail2ban.conf" \
        -o "$d/logrotate.service.d/10-fail2ban.conf"
    tar -C "$d" -czf - . | base64 -w0
    rm -rf "$d"
}

DROPIN_B64=$(dropin_tar_b64)

lxc_yenile() {
    local id=$1 tmp="${1}0" conf hostname depo onboot nameserver tz
    bolum "LXC $id"
    bagli_klon_denetle "$id"
    if [[ -f /etc/pve/local/lxc/$tmp.conf ]]; then
        kotu "CT $tmp" "geçici kimlik zaten var, önce temizleyin" >&2
        return 1
    fi

    conf=$(guest_conf lxc "$id")
    hostname=$(sed -n 's/^hostname: //p' <<< "$conf")
    depo=$(sed -n 's/^rootfs: \([^:]*\):.*/\1/p' <<< "$conf")
    onboot=$(sed -n 's/^onboot: //p' <<< "$conf")
    nameserver=$(sed -n 's/^nameserver: //p' <<< "$conf")
    tz=$(sed -n 's/^timezone: //p' <<< "$conf")
    hostname=${hostname:-template-$id}
    depo=${depo:-local-zfs}
    onboot=${onboot:-1}

    echo "=== [$(date -Is)] LXC $id -> $tmp ($hostname @ $depo)" >> "$LOG_FILE"
    pct clone "$id" "$tmp" --full 1 --hostname "$hostname" --storage "$depo" >> "$LOG_FILE" 2>&1 &
    spin_wait $! "klon $id -> $tmp" "tam kopya alınıyor"
    iyi "klon $id -> $tmp" "hazır"

    pct set "$tmp" -onboot 0 >> "$LOG_FILE" 2>&1
    pct start "$tmp" >> "$LOG_FILE" 2>&1
    for _ in $(seq 1 20); do
        pct exec "$tmp" -- test -e /etc/os-release 2> /dev/null && break
        sleep 1
    done

    # Paralel A+AAAA sorgusunda conntrack 5 sn takılmasın; şablonda tailscale oturumu boşken docker restart 180 sn beklemesin
    pct exec "$tmp" -- bash -c '
        systemctl disable --now systemd-resolved 2>/dev/null || true
        rm -f /etc/resolv.conf /etc/systemd/system/docker.service.d/10-tailscale-dns.conf
        systemctl daemon-reload
        printf "nameserver %s\noptions single-request-reopen\n" "'"${nameserver:-1.1.1.1}"'" > /etc/resolv.conf
    ' >> "$LOG_FILE" 2>&1

    pct exec "$tmp" -- env DEBIAN_FRONTEND=noninteractive bash -c '
        apt-get -o DPkg::Lock::Timeout=120 update
        apt-get -o DPkg::Lock::Timeout=120 -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade
        apt-get -o DPkg::Lock::Timeout=120 -y autoremove --purge
    ' >> "$LOG_FILE" 2>&1 &
    spin_wait $! "apt $tmp" "paketler güncelleniyor"
    iyi "apt $tmp" "güncel"

    local kur_dosya
    kur_dosya=$(mktemp)
    curl -4 -fsSL "$DOT_RAW/Sunucu.sh" | sed '/^sudo reboot$/d' > "$kur_dosya"
    pct push "$tmp" "$kur_dosya" /root/kurulum.sh >> "$LOG_FILE" 2>&1
    rm -f "$kur_dosya"
    pct exec "$tmp" -- env HOME=/root bash /root/kurulum.sh < /dev/null >> "$LOG_FILE" 2>&1 &
    spin_wait $! "Sunucu.sh $tmp" "ortam eşitleniyor"
    iyi "Sunucu.sh $tmp" "tamam"

    if [[ -x $PVE_DIZINI/cloudflared_updater.sh ]]; then
        "$PVE_DIZINI/cloudflared_updater.sh" -y "$tmp" < /dev/null >> "$LOG_FILE" 2>&1 &
        spin_wait $! "cloudflared $tmp" "imaj yenileniyor" || true
        iyi "cloudflared $tmp" "denetlendi"
    fi

    # Drop-in'ler Docker restart'larından sonra yazılır (şablonda tailscale oturumu boş)
    pct exec "$tmp" -- bash -c "
        printf '%s' '$DROPIN_B64' | base64 -d | tar -xzf - -C /etc/systemd/system --no-same-owner
        systemctl daemon-reload
        systemctl disable --now motd-news.timer systemd-resolved 2>/dev/null || true
        systemctl enable unattended-upgrades fail2ban docker 2>/dev/null || true
        docker image prune -f >/dev/null 2>&1 || true
        apt-get -o DPkg::Lock::Timeout=120 clean
        journalctl --vacuum-time=1s >/dev/null 2>&1 || true
        rm -rf /root/kurulum.sh /root/.*_history /root/.cache /tmp/* /var/tmp/* \
            /etc/*.dpkg-old /etc/ssh/*.ucf-dist /etc/.resolv.conf.systemd-resolved.bak /root/.ssh/known_hosts.old
    " >> "$LOG_FILE" 2>&1

    pct stop "$tmp" >> "$LOG_FILE" 2>&1
    pct mount "$tmp" >> "$LOG_FILE" 2>&1
    : > "/var/lib/lxc/$tmp/rootfs/etc/machine-id"
    rm -rf "/var/lib/lxc/$tmp/rootfs/var/lib/tailscale/"*
    pct unmount "$tmp" >> "$LOG_FILE" 2>&1

    pct destroy "$id" --purge 1 >> "$LOG_FILE" 2>&1
    pct clone "$tmp" "$id" --full 1 --hostname "$hostname" --storage "$depo" >> "$LOG_FILE" 2>&1 &
    spin_wait $! "paketle $id" "şablona geri yazılıyor"
    pct set "$id" -onboot "$onboot" >> "$LOG_FILE" 2>&1
    [[ -n $nameserver ]] && pct set "$id" -nameserver "$nameserver" >> "$LOG_FILE" 2>&1
    [[ -n $tz ]] && pct set "$id" -timezone "$tz" >> "$LOG_FILE" 2>&1
    pct template "$id" >> "$LOG_FILE" 2>&1
    pct destroy "$tmp" --purge 1 >> "$LOG_FILE" 2>&1
    iyi "LXC $id" "yenilendi ve şablon yapıldı"

    if [[ -n $YEDEK ]]; then
        vzdump "$id" --storage "$YEDEK" --mode snapshot >> "$LOG_FILE" 2>&1 &
        spin_wait $! "yedek $id" "$YEDEK üzerine yazılıyor"
        iyi "yedek $id" "tamam ($YEDEK)"
    fi
}

vm_yenile() {
    local id=$1 tmp="${1}0" conf ad depo onboot
    bolum "VM $id"
    bagli_klon_denetle "$id"
    if [[ -f /etc/pve/local/qemu-server/$tmp.conf ]]; then
        kotu "VM $tmp" "geçici kimlik zaten var, önce temizleyin" >&2
        return 1
    fi

    conf=$(guest_conf qemu-server "$id")
    ad=$(sed -n 's/^name: //p' <<< "$conf")
    depo=$(sed -n 's/^scsi0: \([^:]*\):.*/\1/p' <<< "$conf")
    onboot=$(sed -n 's/^onboot: //p' <<< "$conf")
    ad=${ad:-vm-template-$id}
    depo=${depo:-local-zfs}
    onboot=${onboot:-1}

    echo "=== [$(date -Is)] VM $id -> $tmp ($ad @ $depo)" >> "$LOG_FILE"
    qm clone "$id" "$tmp" --full 1 --name "$ad" --storage "$depo" >> "$LOG_FILE" 2>&1 &
    spin_wait $! "klon $id -> $tmp" "tam kopya alınıyor"
    iyi "klon $id -> $tmp" "hazır"

    qm set "$tmp" --onboot 0 >> "$LOG_FILE" 2>&1
    qm start "$tmp" >> "$LOG_FILE" 2>&1
    local hazir=0
    for _ in $(seq 1 60); do
        if qm guest exec "$tmp" -- test -e /etc/os-release > /dev/null 2>&1; then
            hazir=1
            break
        fi
        sleep 2
    done
    ((hazir)) || {
        kotu "VM $tmp" "guest agent yanıt vermedi" >&2
        return 1
    }

    # guest exec tek istemcilidir: uzun iş içeride ayrı systemd birimiyle koşar
    local ic_betik b64_betik
    ic_betik=$(
        cat << IC_EOF
#!/usr/bin/env bash
set -euo pipefail
export HOME=/root DEBIAN_FRONTEND=noninteractive
exec > /root/sablon_is.log 2>&1
rm -f /etc/systemd/system/docker.service.d/10-tailscale-dns.conf
systemctl daemon-reload
apt-get -o DPkg::Lock::Timeout=120 update
apt-get -o DPkg::Lock::Timeout=120 -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade
apt-get -o DPkg::Lock::Timeout=120 -y autoremove --purge
curl -4 -fsSL "$DOT_RAW/Sunucu.sh" | sed '/^sudo reboot$/d' > /root/kurulum.sh
bash /root/kurulum.sh < /dev/null
rm -f /root/kurulum.sh
if docker container inspect cloudflared > /dev/null 2>&1; then
    OLD_IMG=\$(docker inspect --format '{{.Image}}' cloudflared)
    docker pull -q cloudflare/cloudflared:latest
    NEW_IMG=\$(docker image inspect --format '{{.Id}}' cloudflare/cloudflared:latest)
    if [[ \$OLD_IMG != "\$NEW_IMG" ]]; then
        python3 - <<'PY'
import json, subprocess
c = json.loads(subprocess.check_output(["docker", "inspect", "cloudflared"], text=True))[0]
hc, cfg = c["HostConfig"], c["Config"]
cmd = ["docker", "run", "-d", "--name", "cloudflared", "--restart", hc["RestartPolicy"]["Name"] or "unless-stopped"]
if hc.get("NetworkMode") and hc["NetworkMode"] != "default":
    cmd += ["--network", hc["NetworkMode"]]
for e in cfg.get("Env") or []:
    if e.startswith("TUNNEL_"):
        cmd += ["-e", e]
cmd += ["cloudflare/cloudflared:latest", *(cfg.get("Cmd") or [])]
subprocess.check_call(["docker", "rm", "-f", "cloudflared"])
subprocess.check_call(cmd)
PY
        docker rmi -f "\$OLD_IMG" > /dev/null 2>&1 || true
    fi
fi
printf '%s' '$DROPIN_B64' | base64 -d | tar -xzf - -C /etc/systemd/system --no-same-owner
systemctl daemon-reload
systemctl disable --now motd-news.timer 2>/dev/null || true
systemctl enable unattended-upgrades fail2ban docker 2>/dev/null || true
systemctl reset-failed 2>/dev/null || true
docker image prune -f > /dev/null 2>&1 || true
apt-get -o DPkg::Lock::Timeout=120 clean
journalctl --vacuum-time=1s > /dev/null 2>&1 || true
rm -rf /root/.*_history /root/.cache /tmp/* /var/tmp/* \
    /etc/*.dpkg-old /etc/ssh/*.ucf-dist /root/.ssh/known_hosts.old
rm -rf /var/lib/tailscale/*
cloud-init clean --logs --machine-id
echo "DONE_OK"
IC_EOF
    )
    b64_betik=$(printf '%s' "$ic_betik" | base64 -w0)
    qm guest exec "$tmp" -- bash -c "printf '%s' '$b64_betik' | base64 -d > /root/sablon_guncelle.sh && chmod +x /root/sablon_guncelle.sh" >> "$LOG_FILE" 2>&1
    qm guest exec "$tmp" -- systemd-run --unit=sablon-is --collect -E HOME=/root /root/sablon_guncelle.sh >> "$LOG_FILE" 2>&1

    (
        for _ in $(seq 1 180); do
            sleep 5
            st=$(qm guest exec "$tmp" -- systemctl is-active sablon-is.service 2> /dev/null | jq -r '.["out-data"] // empty' | tr -d '[:space:]') || st=""
            [[ $st == inactive || $st == failed ]] && break
        done
        qm guest exec "$tmp" -- cat /root/sablon_is.log 2> /dev/null | jq -r '.["out-data"] // empty' >> "$LOG_FILE" || true
        qm guest exec "$tmp" -- grep -q '^DONE_OK$' /root/sablon_is.log > /dev/null 2>&1
    ) &
    spin_wait $! "güncelle $tmp" "apt, Sunucu.sh ve temizlik çalışıyor"
    qm guest exec "$tmp" -- rm -f /root/sablon_guncelle.sh /root/sablon_is.log > /dev/null 2>&1 || true
    iyi "güncelle $tmp" "tamam"

    qm shutdown "$tmp" --timeout 90 >> "$LOG_FILE" 2>&1
    qm destroy "$id" --purge 1 >> "$LOG_FILE" 2>&1
    qm clone "$tmp" "$id" --full 1 --name "$ad" --storage "$depo" >> "$LOG_FILE" 2>&1 &
    spin_wait $! "paketle $id" "şablona geri yazılıyor"
    qm set "$id" --localtime 0 --onboot "$onboot" >> "$LOG_FILE" 2>&1
    qm template "$id" >> "$LOG_FILE" 2>&1
    qm destroy "$tmp" --purge 1 >> "$LOG_FILE" 2>&1
    iyi "VM $id" "yenilendi ve şablon yapıldı"

    if [[ -n $YEDEK ]]; then
        vzdump "$id" --storage "$YEDEK" --mode snapshot >> "$LOG_FILE" 2>&1 &
        spin_wait $! "yedek $id" "$YEDEK üzerine yazılıyor"
        iyi "yedek $id" "tamam ($YEDEK)"
    fi
}

for is in "${ISLER[@]}"; do
    tur=${is%%:*}
    id=${is#*:}
    if [[ $tur == lxc ]]; then
        lxc_yenile "$id"
    else
        vm_yenile "$id"
    fi
done

echo
iyi tamam "bütün şablonlar güncel · log: $LOG_FILE"
echo
