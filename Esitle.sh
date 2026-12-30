#!/usr/bin/env bash
# Sunuculardaki kabuk dotfile'larını bu depoyla eşitler; Proxmox node'unda /root/pve, host/ izleyicileri, ct-buyut ve çalışan CT'ler de.
# Kullanım: ./Esitle.sh [-y] [sunucu]...   (sunucu verilmezse yalnız bu makine; -y olmadan yalnız farkı gösterir, hiçbir şey yazmaz)
# CT'lere ssh gerekmez: node üzerinden `pct exec` ile yazılır. Oh My Zsh kurulmamış makine ve CT (bilerek sade) atlanır.
# Bu makinede ve sunucularda zsh, tmux ve Vim eklentileriyle uv de güncellenir.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
source .dots/.local/lib/KekikStil.sh

UYGULA=0
[[ ${1:-} == -y ]] && {
    UYGULA=1; shift
}

# Liste kurulumla aynı: Kabuk.sh'taki DOTS satırı
eval "$(grep -m1 '^DOTS=' Kabuk.sh)"
YEREL=$(cd .dots && md5sum "${DOTS[@]}")
# Hedefte aynı listenin özeti; eksik dosya "- <ad>" satırıyla gelir ve fark sayılır
OZET="for f in ${DOTS[*]}; do md5sum \"\$f\" 2>/dev/null || echo \"- \$f\"; done"

# Yerel ssh yapılandırması Include'suz okunur (sistem Include'u bu makinede bozuk)
ssh_() { ssh -F "$HOME/.ssh/config" -o BatchMode=yes -o ConnectTimeout=8 "$@"; }

# $1 etiket, $2 hedef ev dizini, kalanı hedefte stdin'den komut koşturan önek: (ssh_ root@h) ya da (ssh_ root@node pct exec ID --)
dots() {
    local etiket=$1 ev=$2 fark; shift 2
    "$@" test -d "$ev/.oh-my-zsh" < /dev/null || {
        sonuk "$etiket" "zsh yok, atlandı"; return 0
    }
    fark=$(diff <(echo "$YEREL") <("$@" sh -s <<< "cd $ev && $OZET") | awk '/^>/ {print $3}' | tr '\n' ' ') || true
    if [[ -z $fark ]]; then
        iyi "$etiket" eşit
    elif ((UYGULA)); then
        tar -C .dots -cf - "${DOTS[@]}" | "$@" tar -xf - -C "$ev" --no-same-owner
        iyi "$etiket" "yazıldı: ${fark% }"
    else
        uyari "$etiket" "farklı: ${fark% }"
    fi
}

# Eklentiler (Oh My Zsh, tmux, Vim) ve uv: UYGULA=0 geride olanı yazar, 1 günceller; "!" satırı güncellenemeyendir. Yalnız ileri sarar,
# yerel değişiklik ezilmez. Bağlantı olan eklenti geliştirme kopyasıdır, atlanır. Kurucuyla gelmeyen uv kendini güncelleyemez, atlanır
ARACLAR=$(
    cat << 'BETIK'
[ "$(id -u)" = 0 ] && export HOME=/root
# pct exec PATH'i /usr/local/bin'siz verir
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH" TERM="${TERM:-xterm-256color}"
[ -d ~/.oh-my-zsh ] || exit 3
depolar=$(for d in ~/.oh-my-zsh ~/.oh-my-zsh/custom/plugins/* ~/.tmux/plugins/* ~/.vim/plugged/*; do [ -e "$d/.git" ] && [ ! -L "$d" ] && echo "$d"; done)
# Uzak varsayılan dal adı değiştiyse (main <-> master) tek-dal klonu yeni dala geçirir
dal_onar() {
    local d=$1 dal
    git -C "$d" symbolic-ref -q HEAD > /dev/null || return 1
    dal=$(git -C "$d" ls-remote --symref origin HEAD 2> /dev/null < /dev/null | awk '$1 == "ref:" && $3 == "HEAD" {sub("refs/heads/", "", $2); print $2}')
    [ -n "$dal" ] || return 1
    git -C "$d" remote set-branches origin "$dal" > /dev/null 2>&1 || return 1
    git -C "$d" fetch -qp origin 2> /dev/null < /dev/null || return 1
    git -C "$d" branch -M "$dal" > /dev/null 2>&1 || return 1
    git -C "$d" branch --set-upstream-to="origin/$dal" "$dal" > /dev/null 2>&1 || return 1
}
# Birlikte indirilir: sırayla makine başına ~16 sn sürüyordu
for d in $depolar; do
    { git -C "$d" fetch -q 2> /dev/null < /dev/null || { [ "$UYGULA" = 1 ] && dal_onar "$d"; } || echo "! ${d##*/}"; } &
done
wait
# Hiç kurulmamış eklenti güncellenecekler arasında görünmez, ayrıca aranır: tmux onu ilk açılışında kurar
for d in $(awk '/^set -g @plugin / {gsub(/\047/, ""); sub(/.*\//, ""); print}' ~/.tmux.conf.local); do
    [ -d ~/.tmux/plugins/"$d" ] || echo "! $d (kurulu değil)"
done
vim=
for d in $depolar; do
    [ "$(git -C "$d" rev-parse HEAD)" != "$(git -C "$d" rev-parse '@{u}' 2> /dev/null)" ] || continue
    case $d in */.vim/*) vim=1 ;; *) [ "$UYGULA" = 0 ] || git -C "$d" merge -q --ff-only '@{u}' > /dev/null 2>&1 || printf '! ' ;; esac
    echo "${d##*/}"
done
[ "$UYGULA$vim" != 11 ] || timeout 300 vim -N -u ~/.vimrc -es -i NONE -c 'PlugUpdate --sync' -c 'qa!' > /dev/null 2>&1 < /dev/null || echo "! Vim eklentileri"
if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/uv/uv-receipt.json" ]; then
    once=$(uv --version)
    if [ "$UYGULA" = 1 ]; then
        uv self update -q 2> /dev/null || echo "! uv"
        [ "$once" = "$(uv --version)" ] || echo uv
    else
        uv self update --dry-run 2>&1 | grep -qi 'would update' && echo uv
    fi
fi
exit 0
BETIK
)

# araclar <hedefte komut koşturan önek>
araclar() {
    local cikti kod=0
    cikti=$("$@" env UYGULA=$UYGULA bash -s <<< "$ARACLAR" | tr '\n' ' ') || kod=$?
    ((kod != 3)) || return 0 # Oh My Zsh yok
    ((kod == 0)) || {
        uyari araçlar "denetlenemedi (çıkış $kod)"; return 0
    }
    if [[ -z $cikti ]]; then
        iyi araçlar güncel
    elif ((UYGULA)) && [[ $cikti != *!* ]]; then
        iyi araçlar "güncellendi: ${cikti% }"
    else
        uyari araçlar "$( ((UYGULA)) && echo güncellenemeyen var || echo geride): ${cikti% }"
    fi
}

# dosyalar <etiket> <rsync argümanları>: rsync'in fark satırlarını etiketli yazar
dosyalar() {
    local etiket=$1 cikti satir; shift
    cikti=$("${rs[@]}" "$@")
    [[ -n $cikti ]] || {
        iyi "$etiket" eşit; return 0
    }
    while IFS= read -r satir; do
        if ((UYGULA)); then iyi "$etiket" "yazıldı: $satir"; else uyari "$etiket" "farklı: $satir"; fi
    done <<< "$cikti"
}

# birimler <etiket> <hedefte komut koşturan önek>: CT'nin systemd ekleri (açılış sırası). Docker ya da fail2ban'sız CT atlanır
birimler() {
    local etiket=$1 kaynak=for_proxmox/for_lxcs/systemd fark; shift
    "$@" sh -c 'test -d /etc/docker || test -d /etc/fail2ban' < /dev/null || return 0
    fark=$(diff <(cd "$kaynak" && md5sum */*.conf) <("$@" sh -s <<< "cd /etc/systemd/system && md5sum $(cd "$kaynak" && echo */*.conf) 2>/dev/null") | awk '/^</ {print $3}' | tr '\n' ' ') || true
    if [[ -z $fark ]]; then
        iyi "$etiket" eşit
    elif ((UYGULA)); then
        tar -C "$kaynak" -cf - . | "$@" tar -xf - -C /etc/systemd/system --no-same-owner
        "$@" systemctl daemon-reload < /dev/null
        iyi "$etiket" "yazıldı: ${fark% }"
    else
        uyari "$etiket" "farklı: ${fark% }"
    fi
}

# cozumleyici <hedefte komut koşturan önek>: Tailscale'in yönettiği resolv.conf'ta ad çözümü systemd-resolved'dan geçmez, ama tailscaled
# DNS'i her yazışında onu yeniden başlatır; açılışta 10 sn'de 5'i aşınca birim düşer. Kullanılmadığı yerde kapatılır
cozumleyici() {
    local durum
    durum=$("$@" sh -s <<< "systemctl is-enabled -q systemd-resolved 2>/dev/null && systemctl is-active -q tailscaled || { echo kapalı; exit 0; }
        grep -q '^hosts:.*resolve' /etc/nsswitch.conf || grep -q '^nameserver 127\.' /etc/resolv.conf && { echo kullanılıyor; exit 0; }
        [ $UYGULA = 1 ] || { echo açık; exit 0; }
        systemctl disable -q --now systemd-resolved && echo kapatıldı") || durum=
    case $durum in
        kapalı | kullanılıyor) iyi çözümleyici "systemd-resolved $durum" ;;
        kapatıldı) iyi çözümleyici "systemd-resolved kapatıldı" ;;
        açık) uyari çözümleyici "farklı: systemd-resolved kullanılmıyor ama açık" ;;
        *) uyari çözümleyici "systemd-resolved denetlenemedi ya da kapatılamadı" ;;
    esac
}

# kullanicilar <etiket öneki> <hedefte root olarak komut koşturan önek>: /home/*/.oh-my-zsh olan kullanıcıların kabuk ve araçlarını eşitler
kullanicilar() {
    local on=$1 ev kul; shift
    while IFS= read -r ev; do
        [[ -n $ev ]] || continue
        kul=${ev#/home/}
        dots "$on ($kul)" "$ev" "$@" runuser -u "$kul" -- env HOME="$ev"
        araclar "$@" runuser -u "$kul" -- env HOME="$ev"
    done < <("$@" sh -s <<< 'for d in /home/*/.oh-my-zsh; do [ -d "$d" ] && echo "${d%/.oh-my-zsh}"; done; :')
}

baslik "kekik eşitle" "$( ((UYGULA)) && echo yazılıyor || echo "yalnız fark, yazmak için -y")"
# Bu makinenin dotfile'ları depoya bağlıdır, yalnız araçları güncellenir
bolum "$HOSTNAME"
araclar
for h in "$@"; do
    bolum "$h"
    dots kabuk /root ssh_ "root@$h"
    araclar ssh_ "root@$h"
    kullanicilar kabuk ssh_ "root@$h"
    ssh_ "root@$h" 'command -v pct' < /dev/null > /dev/null || continue

    # Node: ortak betikler ve disk aşınma kaydı (rsync -n farkı listeler, yazmaz)
    kuru=(-n)
    ((UYGULA)) && kuru=()
    # Yalnız içerik ve izin karşılaştırılır: tarih klonlandığı güne, sahip ve grup yazma izni klonlayan makinenin kullanıcısına ve umask'ına bağlıdır
    rs=(rsync -rlpc --chmod=go-w --itemize-changes "${kuru[@]}" -e "ssh -F $HOME/.ssh/config")
    # Çıktı stili betiklerin yanına gider: node'da Oh My Zsh olmasa da çalışırlar; systemd drop-in'leri şablon yenileme için pve/systemd/ altında
    dosyalar pve --delete --exclude=systemd/ for_proxmox/pve/ .dots/.local/lib/KekikStil.sh "root@$h:/root/pve/"
    dosyalar pve-systemd --delete for_proxmox/for_lxcs/systemd/ "root@$h:/root/pve/systemd/"
    dosyalar smart-iz --chmod=755 for_proxmox/host/smart-iz "root@$h:/etc/cron.daily/smart-iz"
    # Kesinti kapanışı: betik ve birimler; ayar (/etc/kesinti-izle.conf, parola) makinede kalır, buradan yazılmaz
    dosyalar kesinti-izle --chmod=755 for_proxmox/host/kesinti-izle "root@$h:/usr/local/sbin/kesinti-izle"
    dosyalar kesinti-izle --chmod=644 for_proxmox/host/kesinti-izle.service for_proxmox/host/kesinti-izle.timer "root@$h:/etc/systemd/system/"
    # Eşitlik kaydı: saatte bir journal'a tek satır JSON (izleme paneli okur)
    dosyalar esitlik-iz --chmod=755 for_proxmox/host/esitlik-iz "root@$h:/usr/local/sbin/esitlik-iz"
    dosyalar esitlik-iz --chmod=644 for_proxmox/host/esitlik-iz.service for_proxmox/host/esitlik-iz.timer "root@$h:/etc/systemd/system/"
    # Dolan CT diskini büyüten zamanlayıcı; betiği /root/pve'de
    dosyalar ct-buyut --chmod=644 for_proxmox/host/ct-buyut.service for_proxmox/host/ct-buyut.timer "root@$h:/etc/systemd/system/"
    ((UYGULA)) && ssh_ "root@$h" 'systemctl daemon-reload && systemctl enable -q --now kesinti-izle.timer esitlik-iz.timer ct-buyut.timer' < /dev/null

    for id in $(ssh_ "root@$h" "pct list" | awk 'NR > 1 && $2 == "running" {print $1}'); do
        dots "CT $id" /root ssh_ "root@$h" pct exec "$id" --
        araclar ssh_ "root@$h" pct exec "$id" --
        kullanicilar "CT $id" ssh_ "root@$h" pct exec "$id" --
        birimler birimler ssh_ "root@$h" pct exec "$id" --
        cozumleyici ssh_ "root@$h" pct exec "$id" --
    done
done
echo
