# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Depodaki bütün betiklerin terminal çıktısı: palet tmux temasıyla aynı (.tmux.conf.local), kapsüller agnoster gibi powerline.
# Çıktı terminal değilse ya da NO_COLOR tanımlıysa renk ve Nerd Font işareti basılmaz; FORCE_COLOR dosyaya da renkli yazdırır.

# * ${#s} ve ${s:0:n} bayt değil karakter saysın (Türkçe harf, ■); yeni kurulan sunucuda dil ayarı henüz yoktur
[[ ${LC_ALL:-${LC_CTYPE:-${LANG:-}}} == *[Uu][Tt][Ff]* ]] || LC_ALL=C.UTF-8

if [[ -n ${FORCE_COLOR:-} || -t 1 && -z ${NO_COLOR:-} ]]; then
    SIFIR=$'\e[0m' KALIN=$'\e[1m'
    MAVI=$'\e[38;2;120;170;230m' YESIL=$'\e[38;2;80;250;123m' KIRMIZI=$'\e[38;2;255;85;85m'
    SARI=$'\e[38;2;241;250;140m' MOR=$'\e[38;2;189;147;249m' GRI=$'\e[38;2;170;170;170m' SOLUK=$'\e[38;2;110;110;110m'
    KOYU=$'\e[38;2;36;36;36m'
    ZEMIN_MAVI=$'\e[48;2;120;170;230m' ZEMIN_YESIL=$'\e[48;2;80;250;123m' ZEMIN_KIRMIZI=$'\e[48;2;255;85;85m'
    SOL=$'\uE0B6' SAG=$'\uE0B4'
    IYI=$'\uf00c' KOTU=$'\uf00d' UYARI=$'\uf071' BILGI=$'\uf05a' SONUK=$'\uf10c'
else
    SIFIR='' KALIN='' MAVI='' YESIL='' KIRMIZI='' SARI='' MOR='' GRI='' SOLUK='' KOYU=''
    ZEMIN_MAVI='' ZEMIN_YESIL='' ZEMIN_KIRMIZI='' SOL='[' SAG=']'
    IYI=● KOTU=● UYARI=● BILGI=● SONUK=●
fi
KARELER=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
ETIKET=14 # etiket sütununun genişliği; uzun adlı liste kendi betiğinde büyütür

# ? Başlık ve satırlar ----------------------------------------------------------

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

# hedefler <Makefile>: `hedef: ## açıklama` satırlarını listeler, `##@ BÖLÜM` satırı bölüm açar; açıklama yalnız hedefin yanında yazılır
hedefler() {
    local s
    while IFS= read -r s; do
        if [[ $s == '##@ '* ]]; then
            bolum "${s:4}"
        # * [a-z] yazılmaz: Türkçe yerelde "i" aralığa girmez
        elif [[ $s =~ ^([^[:space:]:#]+):.*\ \#\#\ (.+)$ ]]; then
            komut "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
        fi
    done < "$1"
    printf '\n'
}

# iyi | kotu | uyari | bilgi | sonuk <etiket> <değer>; dolgu elle: printf'in %-14s'i Türkçe harfte bayt sayar
_satir() {
    local bosluk=$((ETIKET > ${#2} ? ETIKET - ${#2} : 0))
    printf '    %s%s%s %s%*s %s%s%s\n' "$1" "$4" "$SIFIR" "$2" "$bosluk" '' "$GRI" "$3" "$SIFIR"
}
iyi() { _satir "$YESIL" "$1" "${2:-}" "$IYI"; }
kotu() { _satir "$KIRMIZI" "$1" "${2:-}" "$KOTU"; }
uyari() { _satir "$SARI" "$1" "${2:-}" "$UYARI"; }
bilgi() { _satir "$MAVI" "$1" "${2:-}" "$BILGI"; }
sonuk() { _satir "$SOLUK" "$1" "${2:-}" "$SONUK"; }

# servis_kapsulu <birim>: aktif yeşil, değilse kırmızı
servis_kapsulu() {
    if systemctl is-active --quiet "$1"; then kapsul "$YESIL" "$ZEMIN_YESIL" "$IYI aktif"; else kapsul "$KIRMIZI" "$ZEMIN_KIRMIZI" "$KOTU pasif"; fi
}

# ? Tablo -----------------------------------------------------------------------

# tablo <AD:genişlik>...: başlık satırı ve altındaki çizgi; satırlar aynı genişliklerle `satir`dan
tablo() {
    local s h=() cizgi
    _GEN=()
    for s in "$@"; do
        _GEN+=("${s##*:}")
        h+=("$GRI$KALIN" "${s%:*}")
    done
    satir "${h[@]}"
    printf -v cizgi '%*s' $(($(
        IFS=+
        echo "$((${_GEN[*]}))"
    ) + 2 * (${#_GEN[@]} - 1))) ''
    printf '    %s%s%s\n' "$SOLUK" "${cizgi// /─}" "$SIFIR"
}

# satir <renk> <metin> [<renk> <metin>]...: sığmayan metin … ile kesilir; tablodan fazla hücre sona olduğu gibi eklenir
satir() {
    local i=0 g m s=''
    while (($#)); do
        g=${_GEN[i]:-0} m=$2
        ((g > 0 && ${#m} > g)) && m=${m:0:g-1}…
        printf -v m '%s%*s' "$m" $((g > ${#m} ? g - ${#m} : 0)) ''
        s+="$1$m$SIFIR  "
        shift 2
        i=$((i + 1))
    done
    printf '    %s\n' "${s%  }"
}

# cubuk <yüzde> <genişlik>: ■■■······
cubuk() {
    local n=$(($1 * $2 / 100)) dolu bos
    (($1 > 0 && n == 0)) && n=1
    ((n > $2)) && n=$2
    printf -v dolu '%*s' "$n" ''
    printf -v bos '%*s' $(($2 - n)) ''
    printf '%s%s' "${dolu// /■}" "${bos// /·}"
}

# ? Kurulum adımları ------------------------------------------------------------
# Terminalde her adım tek satırdır: döner işaret, süre, sonunda renkli nokta. Komutların çıktısı günlüğe gider; adım durursa günlüğün
# sonu ekrana basılır. Terminal yoksa (cron, boru, başka kurulumun içinden çağrı) çıktı gizlenmez, olduğu gibi akar.

# kurulum <ad> <alt metin> <adım sayısı>
kurulum() {
    _TOPLAM=$3 _SIRA=0 _BASLANGIC=$SECONDS _GUNLUK='' _ADIM='' _DONEN='' _SUDO='' _UST=0
    # * Uçlar ve işaretler düz: yeni makinede Nerd Font henüz kurulu değildir
    [[ -n $MAVI ]] && SOL='' SAG='' IYI=● KOTU=● UYARI=● BILGI=● SONUK=●
    baslik "$1" "kurulum · $2"
    printf '\n'
    # * Uyarılar dosyada: alt kabukta ve çağrılan kurulumda verilen de sondaki özete girer
    [[ -n ${KEKIK_UYARILAR:-} ]] || {
        KEKIK_UYARILAR=$(mktemp)
        export KEKIK_UYARILAR
        _UST=1
    }
    if [[ -t 1 ]]; then
        mkdir -p ~/.cache
        _GUNLUK=~/.cache/${1// /-}-kurulum.log
        : > "$_GUNLUK"
        exec {_EKRAN}>&1
    fi
    set -E
    trap '_hata $? "$BASH_COMMAND"' ERR
    trap _cikis EXIT
}

# Parola adımlardan önce bir kez sorulur, uzun derlemede süresi dolmasın diye yenilenir
sudo_ac() {
    ((EUID == 0)) && return
    sudo -n true 2> /dev/null || sudo -v || {
        kotu sudo "yetki alınamadı"; exit 1
    }
    { while kill -0 $$ 2> /dev/null; do
        sudo -n true
        sleep 50
    done; } > /dev/null 2>&1 < /dev/null &
    _SUDO=$!
}

# adim <metin> <komut> [argüman]...: komut bu kabukta koşar (değişkenleri kalır); girdisi kapalıdır, `curl | bash`ta betiğin kalanını yutamaz
adim() {
    local once
    _ADIM=$1 _ADIM_BASI=$SECONDS; shift
    _SIRA=$((_SIRA + 1))
    once=$(wc -l < "$KEKIK_UYARILAR")
    if [[ -z $_GUNLUK ]]; then
        printf '  %s/%s %s\n' "$_SIRA" "$_TOPLAM" "$_ADIM"
        "$@" < /dev/null
    else
        printf '\n=== %s/%s %s\n' "$_SIRA" "$_TOPLAM" "$_ADIM" >> "$_GUNLUK"
        _don &
        _DONEN=$!
        "$@" < /dev/null >> "$_GUNLUK" 2>&1
        _dur
        if (($(wc -l < "$KEKIK_UYARILAR") > once)); then
            _adim_satiri "$SARI" "$UYARI"
        else
            _adim_satiri "$YESIL" "$IYI"
        fi
        printf '\n'
    fi
    _ADIM=''
}

# uyar <metin>: kurulumu durdurmayan eksik; adımı sarıya çevirir, sonda yinelenir
uyar() {
    printf 'UYARI: %s\n' "$1"
    printf '%s\n' "$1" >> "$KEKIK_UYARILAR"
}

# paket_kur <kurucu> [argüman]... -- <paket>...: toplu kurulum düşerse paketler tek tek denenir; kurulamayan uyarı olur, kalanı kurulur
paket_kur() {
    local kurucu=() paket
    while [[ $1 != -- ]]; do
        kurucu+=("$1"); shift
    done
    shift
    "${kurucu[@]}" "$@" && return
    for paket in "$@"; do
        "${kurucu[@]}" "$paket" || uyar "kurulamadı: $paket"
    done
}

# bitti: süre, uyarılar ve günlüğün yeri
bitti() {
    local n s=$((SECONDS - _BASLANGIC)) ozet
    printf -v ozet '%d sn' $((s % 60))
    ((s >= 60)) && ozet="$((s / 60)) dk $ozet"
    n=$(wc -l < "$KEKIK_UYARILAR")
    ((_UST && n)) && ozet+=" · $n uyarı"
    [[ -n $_GUNLUK ]] && ozet+=" · günlük: ${_GUNLUK/#"$HOME"/\~}"
    printf '\n'
    iyi tamam "$ozet"
    if ((_UST)); then while IFS= read -r s; do uyari uyarı "$s"; done < "$KEKIK_UYARILAR"; fi
}

_adim_satiri() {
    local s=$((SECONDS - _ADIM_BASI)) bosluk=$((${#_ADIM} < 30 ? 30 - ${#_ADIM} : 0))
    printf '\r\e[K  %s%s%s %s%*d/%d%s  %s%*s %s%d:%02d%s' "$1" "$2" "$SIFIR" "$MAVI$KALIN" "${#_TOPLAM}" "$_SIRA" "$_TOPLAM" "$SIFIR" \
        "$_ADIM" "$bosluk" '' "$SOLUK" $((s / 60)) $((s % 60)) "$SIFIR"
}

_don() {
    local k
    printf '\e[?25l'
    while kill -0 $$ 2> /dev/null; do
        for k in "${KARELER[@]}"; do
            _adim_satiri "$MAVI" "$k"
            sleep 0.1
        done
    done
}

_dur() {
    [[ -n $_DONEN ]] || return 0
    kill "$_DONEN" 2> /dev/null || true
    wait "$_DONEN" 2> /dev/null || true
    _DONEN=''
    printf '\e[?25h'
}

# `set -e` kullanmayan kurulumda düşen komut uyarı olur; kullananda kurulum zaten durur
_hata() {
    [[ $- == *e* || -z $_ADIM ]] && return
    local satir=${2%%$'\n'*}
    ((${#satir} > 60)) && satir=${satir:0:59}…
    [[ $satir == '"$@"'* ]] && satir=başarısız
    satir="$_ADIM: $satir (kod $1)"
    # * Aynı hata işlevden çağırana dönerken yeniden bildirilir, bir kez yazılır
    [[ $(tail -n 1 "$KEKIK_UYARILAR") == "$satir" ]] || uyar "$satir" >> "${_GUNLUK:-/dev/stdout}"
}

_cikis() {
    local kod=$?
    trap - ERR
    if [[ -n $_GUNLUK ]]; then
        exec >&"$_EKRAN" 2>&1
        _dur
        if ((kod)) && [[ -n $_ADIM ]]; then
            _adim_satiri "$KIRMIZI" "$KOTU"
            printf '\n\n'
            sed "1,/^=== $_SIRA\//d" "$_GUNLUK" | tail -n 20 | while IFS= read -r s; do printf '    %s%s%s\n' "$SOLUK" "$s" "$SIFIR"; done
            printf '\n'
            kotu durdu "$_ADIM · kod $kod · günlük: ${_GUNLUK/#"$HOME"/\~}"
        fi
        printf '\n'
    elif ((kod)); then
        kotu durdu "${_ADIM:-kurulum} · kod $kod"
    fi
    [[ -n $_SUDO ]] && kill "$_SUDO" 2> /dev/null
    ((_UST)) && rm -f "$KEKIK_UYARILAR"
    # * Betik geçici dosya bırakıyorsa `temizlik` işlevini tanımlar
    declare -F temizlik > /dev/null && temizlik

    exit "$kod"
}
