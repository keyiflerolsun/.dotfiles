# Terminal çıktısının ortak stili: palet tmux temasıyla aynı (.dots/.tmux.conf.local), kapsüller agnoster gibi powerline.
# Çıktı terminal değilse ya da NO_COLOR tanımlıysa renk ve Nerd Font işareti basılmaz.
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
    SIFIR=$'\e[0m' KALIN=$'\e[1m'
    MAVI=$'\e[38;2;120;170;230m' YESIL=$'\e[38;2;80;250;123m' KIRMIZI=$'\e[38;2;255;85;85m'
    SARI=$'\e[38;2;241;250;140m' GRI=$'\e[38;2;170;170;170m'
    KOYU=$'\e[38;2;36;36;36m'
    ZEMIN_MAVI=$'\e[48;2;120;170;230m' ZEMIN_YESIL=$'\e[48;2;80;250;123m' ZEMIN_KIRMIZI=$'\e[48;2;255;85;85m'
    SOL=$'\uE0B6' SAG=$'\uE0B4'
else
    SIFIR='' KALIN='' MAVI='' YESIL='' KIRMIZI='' SARI='' GRI='' KOYU=''
    ZEMIN_MAVI='' ZEMIN_YESIL='' ZEMIN_KIRMIZI='' SOL='[' SAG=']'
fi

# kapsul <ön plan rengi> <zemin rengi> <metin>: yuvarlak uçlu, koyu yazılı etiket
kapsul() {
    printf '%s%s%s%s %s %s%s%s%s' "$1" "$SOL" "$SIFIR" "$2$KOYU$KALIN" "$3" "$SIFIR" "$1" "$SAG" "$SIFIR"
}

# baslik <ad> <alt metin> [durum kapsülü]
baslik() {
    printf '\n  %s  %s%s%s' "$(kapsul "$MAVI" "$ZEMIN_MAVI" "$1")" "$GRI" "$2" "$SIFIR"
    [[ -n ${3:-} ]] && printf '  %s' "$3"
    printf '\n'
}

bolum() { printf '\n  %s%s%s\n' "$GRI$KALIN" "$1" "$SIFIR"; }

# komut <ad> <açıklama>
komut() { printf '    %s%-12s%s %s\n' "$MAVI" "$1" "$SIFIR" "$2"; }

# iyi | kotu | uyari <etiket> <değer>
_satir() { printf '    %s●%s %-10s %s%s%s\n' "$1" "$SIFIR" "$2" "$GRI" "$3" "$SIFIR"; }
iyi() { _satir "$YESIL" "$1" "${2:-}"; }
kotu() { _satir "$KIRMIZI" "$1" "${2:-}"; }
uyari() { _satir "$SARI" "$1" "${2:-}"; }

# adim <sıra> <toplam> <metin>
adim() { printf '  %s%s/%s%s %s\n' "$MAVI$KALIN" "$1" "$2" "$SIFIR" "$3"; }

# servis_kapsulu <birim>: aktif yeşil, değilse kırmızı
servis_kapsulu() {
    if systemctl is-active --quiet "$1"; then kapsul "$YESIL" "$ZEMIN_YESIL" "● aktif"; else kapsul "$KIRMIZI" "$ZEMIN_KIRMIZI" "○ pasif"; fi
}
