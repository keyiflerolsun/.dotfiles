#!/usr/bin/env bash
# Immich CT'sinde /root/immich-viz.sh: yükleme klasörleri, kullanıcı kütüphaneleri, disk durumu. `du` bütün yüklemeleri taradığı
# için pano girişte beklemeden basılır, 10 dakikadan eskiyse arka planda yenilenir (/root/.bashrc):
#   if [[ $- == *i* ]]; then
#       PANO=/root/.cache/immich-viz.txt
#       [[ -s $PANO ]] && cat "$PANO"
#       if [[ ! -s $PANO || -n $(find "$PANO" -mmin +10 2>/dev/null) ]]; then
#           (flock -n 9 && FORCE_COLOR=1 bash /root/immich-viz.sh > "$PANO.yeni" && mv "$PANO.yeni" "$PANO") 9>"$PANO.kilit" >/dev/null 2>&1 &
#           disown
#       fi
#   fi

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/../../.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

UPLOAD=/opt/immich/upload

# boyut_cubugu <12G|700M>: G başına bir kare, en çok 24
boyut_cubugu() {
    local n=0 tam=${1%%[.,GKMT]*}
    case $1 in
        *T) n=24 ;;
        *G) n=$((${tam:-0} > 24 ? 24 : ${tam:-0})) ;;
    esac
    cubuk $(((n * 100 + 23) / 24)) 24
}

# Bütün ağaç tek geçişte: üst klasörler, kütüphane kullanıcıları ve toplam aynı du çıktısından
DU=$(du -h --max-depth=2 "$UPLOAD/" 2> /dev/null)

baslik "immich" "$UPLOAD"

bolum "KLASÖRLER"
tablo "KLASÖR:16" "BOYUT:7" "DAĞILIM:24"
while IFS=$'\t' read -r size path; do
    folder=${path##*/}
    if [[ $size == *[GT]* ]]; then renk=$SARI; else renk=$YESIL; fi
    [[ $folder == library ]] && renk=$MAVI
    satir '' "$folder" "$renk" "$size" "$renk" "$(boyut_cubugu "$size")"
done < <(awk -F'\t' -v u="$UPLOAD" '$2 ~ "^" u "/[^/]+$"' <<< "$DU" | sort -h)
satir "$KALIN" toplam "$KALIN" "$(awk -F'\t' -v u="$UPLOAD/" '$2 == u {print $1}' <<< "$DU")"

bolum "KULLANICILAR"
tablo "KULLANICI:16" "BOYUT:7" "DAĞILIM:24"
while IFS=$'\t' read -r size path; do
    satir '' "${path##*/}" "$MOR" "$size" "$MOR" "$(boyut_cubugu "$size")"
done < <(awk -F'\t' -v u="$UPLOAD/library/" 'index($2, u) == 1 && substr($2, length(u) + 1) !~ /\//' <<< "$DU" | sort -rh)

read -r _ _ _ AVAIL USAGE _ < <(df -h "$UPLOAD/" | tail -1)
echo
if ((${USAGE%\%} > 90)); then durum=kotu; elif ((${USAGE%\%} > 80)); then durum=uyari; else durum=iyi; fi
"$durum" disk "$USAGE dolu · boş $AVAIL"
echo
