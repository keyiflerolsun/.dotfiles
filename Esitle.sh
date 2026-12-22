#!/usr/bin/env bash
# Sunuculardaki kabuk dotfile'larını bu depoyla eşitler; Proxmox node'unda /root/pve, smart-iz, kesinti-izle, esitlik-iz ve çalışan CT'ler de.
# Kullanım: ./Esitle.sh [-y] <sunucu>...   (-y olmadan yalnız farkı gösterir, hiçbir şey yazmaz)
# CT'lere ssh gerekmez: node üzerinden `pct exec` ile yazılır. Oh My Zsh kurulmamış makine ve CT (bilerek sade) atlanır.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
source .dots/.local/lib/KekikStil.sh

UYGULA=0
[[ ${1:-} == -y ]] && {
    UYGULA=1; shift
}
(($#)) || {
    sed -n '3p' "$0" | sed 's/^# //'; exit 1
}

# Liste kurulumla aynı: Kabuk.sh'taki DOTS satırı
eval "$(grep -m1 '^DOTS=' Kabuk.sh)"
YEREL=$(cd .dots && md5sum "${DOTS[@]}")
# Hedefte aynı listenin özeti; eksik dosya "- <ad>" satırıyla gelir ve fark sayılır
OZET="cd /root && for f in ${DOTS[*]}; do md5sum \"\$f\" 2>/dev/null || echo \"- \$f\"; done"

# Yerel ssh yapılandırması Include'suz okunur (sistem Include'u bu makinede bozuk)
ssh_() { ssh -F "$HOME/.ssh/config" -o BatchMode=yes -o ConnectTimeout=8 "$@"; }

# $1 etiket, kalanı hedefte stdin'den komut koşturan önek: (ssh_ root@h) ya da (ssh_ root@node pct exec ID --)
dots() {
    local etiket=$1 fark; shift
    "$@" test -d /root/.oh-my-zsh < /dev/null || {
        sonuk "$etiket" "zsh yok, atlandı"; return 0
    }
    fark=$(diff <(echo "$YEREL") <("$@" sh -s <<< "$OZET") | awk '/^>/ {print $3}' | tr '\n' ' ') || true
    if [[ -z $fark ]]; then
        iyi "$etiket" eşit
    elif ((UYGULA)); then
        tar -C .dots -cf - "${DOTS[@]}" | "$@" tar -xf - -C /root --no-same-owner
        iyi "$etiket" "yazıldı: ${fark% }"
    else
        uyari "$etiket" "farklı: ${fark% }"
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

baslik "kekik eşitle" "$( ((UYGULA)) && echo yazılıyor || echo "yalnız fark, yazmak için -y")"
for h in "$@"; do
    bolum "$h"
    dots kabuk ssh_ "root@$h"
    ssh_ "root@$h" 'command -v pct' < /dev/null > /dev/null || continue

    # Node: ortak betikler ve disk aşınma kaydı (rsync -n farkı listeler, yazmaz)
    kuru=(-n)
    ((UYGULA)) && kuru=()
    # Sahip yerel kullanıcıdan alınmaz: node'da dosyalar root'undur
    rs=(rsync -ac --no-owner --no-group --itemize-changes "${kuru[@]}" -e "ssh -F $HOME/.ssh/config")
    # Çıktı stili betiklerin yanına gider: node'da Oh My Zsh olmasa da çalışırlar
    dosyalar pve --delete for_proxmox/pve/ .dots/.local/lib/KekikStil.sh "root@$h:/root/pve/"
    dosyalar smart-iz --chmod=755 for_proxmox/host/smart-iz "root@$h:/etc/cron.daily/smart-iz"
    # Kesinti kapanışı: betik ve birimler; ayar (/etc/kesinti-izle.conf, parola) makinede kalır, buradan yazılmaz
    dosyalar kesinti-izle --chmod=755 for_proxmox/host/kesinti-izle "root@$h:/usr/local/sbin/kesinti-izle"
    dosyalar kesinti-izle --chmod=644 for_proxmox/host/kesinti-izle.service for_proxmox/host/kesinti-izle.timer "root@$h:/etc/systemd/system/"
    # Eşitlik kaydı: saatte bir journal'a tek satır JSON (izleme paneli okur)
    dosyalar esitlik-iz --chmod=755 for_proxmox/host/esitlik-iz "root@$h:/usr/local/sbin/esitlik-iz"
    dosyalar esitlik-iz --chmod=644 for_proxmox/host/esitlik-iz.service for_proxmox/host/esitlik-iz.timer "root@$h:/etc/systemd/system/"
    ((UYGULA)) && ssh_ "root@$h" 'systemctl daemon-reload && systemctl enable -q --now kesinti-izle.timer esitlik-iz.timer' < /dev/null

    for id in $(ssh_ "root@$h" "pct list" | awk 'NR > 1 && $2 == "running" {print $1}'); do
        dots "CT $id" ssh_ "root@$h" pct exec "$id" --
    done
done
echo
