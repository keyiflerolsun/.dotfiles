#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Bilinen servis, DNS ve oyun sunucularına tek ping atıp gecikmeyi listeler: 60 ms altı yeşil, 150 ms altı sarı, yanıt yoksa "yanıt yok".
# Satır biçimi: "# Başlık" bölüm açar, "» Alt başlık" alt bölüm, "Ad|adres" ölçülen hedef.
# Kişisel hedefler (sağlayıcının POP noktası gibi) PING_EK ortam değişkeninde aynı biçimle listenin başına eklenir.

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"
ETIKET=26

HEDEFLER="$PING_EK"'
# Dijital Servisler
Google|google.com
Netflix|45.12.55.34
BluTV|195.87.177.143
Disney+ IPv6|2001:1900:2322:c00f::1fc
Discord|discord.gg
Twitch|twitch.tv
# DNS Sunucuları
Google DNS|8.8.8.8
Google DNS IPv6|2001:4860:4860::8888
CloudFlare (WARP)|1.1.1.1
CloudFlare IPv6|2606:4700:4700::1111
AdGuard DNS|dns.adguard.com
Next DNS|dns1.nextdns.io
# Amazon Sunucuları
AWS Frankfurt|52.29.63.252
AWS Londra|52.94.15.16
AWS Ireland|54.72.255.252
# Oyun Sunucuları
» Valve
Viyana|146.66.155.69
Polonya|155.133.226.71
Fransa|155.133.226.68
Frankfurt|162.254.197.52
» Riot Games
Türkiye|104.160.143.212
Avrupa|104.160.143.124
» PUBG
PUBG PC Frankfurt|35.156.63.252
PUBG Mobile|162.62.97.238
'

# Eski iputils ve Termux'ta IPv6 adresi ayrı komutla
if command -v ping6 &> /dev/null; then ping6=(ping6); else ping6=(ping -6); fi

baslik "ping" "$(date +'%d.%m.%Y %H:%M:%S')"

while IFS= read -r satir; do
    case $satir in
        '') ;;
        '# '*) bolum "${satir#\# }" ;;
        '» '*) printf '\n    %s%s%s\n' "$MAVI" "${satir#» }" "$SIFIR" ;;
        *)
            ad=${satir%%|*} adres=${satir#*|}
            komut=(ping)
            [[ $adres == *:* ]] && komut=("${ping6[@]}")
            ms=$("${komut[@]}" -c 1 -W 2 "$adres" 2> /dev/null | awk -F/ '/^rtt|^round-trip/ { print $5 }')
            tam=${ms%%.*}
            if [[ -z $ms ]]; then
                kotu "$ad" "yanıt yok"
            elif ((tam < 60)); then
                iyi "$ad" "$ms ms"
            elif ((tam < 150)); then
                uyari "$ad" "$ms ms"
            else kotu "$ad" "$ms ms"; fi
            ;;
    esac
done <<< "$HEDEFLER"
echo
