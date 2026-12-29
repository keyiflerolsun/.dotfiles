#!/usr/bin/env bash
# USB'den bağlı telefonu Wi-Fi üzerinden adb'ye geçirir, ekranını scrcpy ile açar.
# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

baslik "scrcpy" "telefon ekranı"
echo
telefon_ip_adresi=$(adb shell ip route < /dev/null | awk '{print $9; exit}')
[[ -n $telefon_ip_adresi ]] || {
    kotu telefon "bulunamadı: USB hata ayıklama ve Wi-Fi açık olmalı"; exit 1
}
adb tcpip 5555 > /dev/null
adb connect "$telefon_ip_adresi:5555" > /dev/null
iyi telefon "$telefon_ip_adresi:5555"
echo

# scrcpy --bit-rate 2M --max-size 800
# scrcpy -b2M -m800  # kısa version
scrcpy -Swt --disable-screensaver < /dev/null
