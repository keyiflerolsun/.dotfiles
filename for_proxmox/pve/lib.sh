#!/usr/bin/env bash
# pve/ betiklerinin ortak işlevleri.

export LC_ALL=C.UTF-8 # ${#s} ve ${s:0:n} bayt değil karakter saysın (Türkçe harf, ■)

# * Çıktı stili: node'a Esitle.sh bu dizine koyar, depoda .dots altındadır
PVE_DIZINI=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
if [[ -f $PVE_DIZINI/KekikStil.sh ]]; then source "$PVE_DIZINI/KekikStil.sh"; else source "$PVE_DIZINI/../../.dots/.local/lib/KekikStil.sh"; fi

# banner <ad> <alt metin>; vizor (TERM=dumb) node'ları art arda bastığı için ekran silinmez
banner() {
    [[ -t 1 && $TERM != dumb ]] && clear
    baslik "$1" "$2"
}

# yuzde <yüzde> <çubuk genişliği>: " 42% ■■■■······"
yuzde() { printf '%3d%% %s' "$1" "$(cubuk "$1" "$2")"; }

need_pve() {
    ((EUID == 0)) && [[ -d /etc/pve/nodes ]] && return
    kotu proxmox "node üzerinde root olarak çalıştırın" >&2

    exit 1
}

lock() {
    exec 9> "/run/pve-$1.lock"
    flock -n 9 || {
        kotu "$1" "zaten çalışıyor" >&2; exit 1
    }
}

confirm() {
    local answer
    printf '\n    %s%s (E/H):%s ' "$SARI" "$1" "$SIFIR"
    read -r answer
    [[ $answer == [Ee] ]]
}

# Node adı MagicDNS ile Tailscale IP'sine çözülür, Tailscale SSH tarayıcı onayı bekler; küme IP'si ve
# pve'nin node başına tuttuğu host anahtarı kullanılır
rsh() {
    local ip
    ip=$(jq -r --arg n "$1" '.nodelist[$n].ip // empty' /etc/pve/.members 2> /dev/null)
    ssh -o BatchMode=yes -o ConnectTimeout=8 -o HostKeyAlias="$1" \
        -o UserKnownHostsFile="/etc/pve/nodes/$1/ssh_known_hosts" "root@${ip:-$1}" "${@:2}"
}

# spin_wait <pid> <etiket> <metin>: iş bitene dek döner işaret; satır silinir, sonucu çağıran yazar
spin_wait() {
    local pid=$1 frame rc=0 pad=$((ETIKET > ${#2} ? ETIKET - ${#2} : 0))
    if [[ -t 1 ]]; then
        while kill -0 "$pid" 2> /dev/null; do
            for frame in "${KARELER[@]}"; do
                kill -0 "$pid" 2> /dev/null || break
                printf '\r\e[K    %s%s%s %s%*s %s%s%s' "$MAVI" "$frame" "$SIFIR" "$2" "$pad" '' "$GRI" "$3" "$SIFIR"
                sleep 0.1
            done
        done
        printf '\r\e[K'
    fi
    # Ctrl+C wait'i erken döndürür; iş bitene kadar beklenir
    while :; do
        rc=0
        wait "$pid" || rc=$?
        kill -0 "$pid" 2> /dev/null || break
    done

    return "$rc"
}

# node<TAB>vmid<TAB>ad<TAB>durum
cluster_cts() {
    pvesh get /cluster/resources --type vm --output-format json \
        | jq -r '.[] | select(.type == "lxc") | [.node, .vmid, .name, .status] | @tsv' \
        | sort -k1,1 -k2,2n
}

# storage.cfg bölümü: "tür: ad" başlığı ve altındaki girintili satırlar
storage_get() {
    awk -v s="$1" -v k="$2" '
        /^[a-z]+: / { cur = $2; if (cur == s) type = substr($1, 1, length($1) - 1); next }
        cur == s && $1 == k { print $2; exit }
        END { if (k == "type" && type != "") print type }' /etc/pve/storage.cfg
}

# snapshot bölümleri hariç ana bölüm
guest_conf() {
    awk '/^\[/ {exit} {print}' "/etc/pve/$1/$2.conf" 2> /dev/null
}

# Kök disk: CT_STORE CT_SIZE CT_QUOTA CT_USED CT_DS CT_REFQUOTA CT_RAW CT_LOCK CT_TEMPLATE
ct_disk() {
    local vmid=$1 status=$2 conf rootfs volid path kb
    conf=$(guest_conf lxc "$vmid")
    rootfs=$(sed -n 's/^rootfs: //p' <<< "$conf")
    CT_LOCK=$(sed -n 's/^lock: //p' <<< "$conf")
    CT_TEMPLATE=$(sed -n 's/^template: //p' <<< "$conf")
    volid=${rootfs%%,*}
    CT_STORE=${volid%%:*}
    CT_SIZE=$(grep -o 'size=[0-9.]*[KMGT]' <<< "$rootfs")
    CT_SIZE=${CT_SIZE#size=}
    CT_QUOTA=0
    CT_USED=0
    CT_DS=''
    CT_REFQUOTA=0
    CT_RAW=''
    [[ -n $CT_SIZE ]] && CT_QUOTA=$(numfmt --from=iec "$CT_SIZE")
    [[ -n $CT_STORE ]] || return 0
    if [[ $(storage_get "$CT_STORE" type) == zfspool ]]; then
        CT_DS="$(storage_get "$CT_STORE" pool)/${volid#*:}"
        {
            read -r CT_USED
            read -r CT_REFQUOTA
        } < <(zfs get -Hpo value referenced,refquota "$CT_DS" 2> /dev/null)
        CT_USED=${CT_USED:-0}
        CT_REFQUOTA=${CT_REFQUOTA:-0}

        return 0
    fi
    path=$(pvesm path "$volid" 2> /dev/null)
    if [[ -d $path ]]; then
        CT_USED=$(timeout 5 du -sb "$path" 2> /dev/null | cut -f1)
    elif [[ -f $path ]]; then
        CT_RAW=$path
        # raw imajda du sanal boyutu verir; gerçek kullanım çalışan CT'nin içinden
        [[ $status == running ]] && kb=$(pct exec "$vmid" -- df -k / 2> /dev/null | awk 'NR == 2 {print $3}')
        [[ -n $kb ]] && CT_USED=$((kb * 1024))
    fi
    CT_USED=${CT_USED:-0}
}
