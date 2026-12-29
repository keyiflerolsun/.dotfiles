#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# UNIX Sistemler için SSTPC Bağlantı Aracı

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/../.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# ? Argüman kontrolü
if [ "$#" -ne 3 ]; then
    kotu kullanım "$0 KULLANICI SIFRE DOMAIN"
    exit 1
fi

# ? Argümanları değişkenlere ata
KULLANICI_ADI=$1
SIFRE=$2
DOMAIN=$3

# ? VPN bağlantısını başlat ve PID'yi al
baslik "sstp vpn" "$DOMAIN"
echo
bilgi vpn "bağlanıyor"
sudo sstpc --log-level 4 --log-stderr --cert-warn --tls-ext --user "$KULLANICI_ADI" --password "$SIFRE" "$DOMAIN" usepeerdns require-mschap-v2 noauth noipdefault noccp refuse-eap refuse-pap refuse-mschap &
VPN_PID=$!

# ? Birkaç saniye bekleyin
sleep 5

# ? PPP VPN arayüzünü al
VPN_ARAYUZ=$(ip addr show | grep 'inet.*ppp' | awk '{print $NF}' | head -n 1)

# ? VPN IP adresini, gateway'i ve subnet'i al
if [[ ! -z "$VPN_ARAYUZ" ]]; then
    VPN_IP=$(ip addr show $VPN_ARAYUZ | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1)
    VPN_GATEWAY=$(ip route | grep -m 1 "$VPN_ARAYUZ" | awk '{print $1}' | cut -d'/' -f1)
    VPN_SUBNET=$(echo $VPN_GATEWAY | cut -d'.' -f1-3).0/16
    # VPN_SUBNET=$(echo $VPN_GATEWAY | cut -d'.' -f1-3).0/24

    iyi vpn "bağlandı · $VPN_ARAYUZ"
    bilgi "ip" "$VPN_IP"
    bilgi "gateway" "$VPN_GATEWAY"
    bilgi "subnet" "$VPN_SUBNET"

    # Rota zaten varsa eklemeye çalışmadan önce kontrol et
    if ip route show | grep -q "$VPN_SUBNET via $VPN_IP"; then
        iyi rota "zaten var: $VPN_SUBNET via $VPN_IP"
    else
        sudo ip route add $VPN_SUBNET via $VPN_IP dev $VPN_ARAYUZ
        iyi rota "eklendi: $VPN_SUBNET via $VPN_IP"
    fi
else
    kotu vpn "bağlanamadı ya da PPP arayüzü oluşmadı"
    exit 1
fi

# ? Temizlik fonksiyonu
temizlik() {
    echo
    bilgi vpn "kapatılıyor"

    # ? Rota mevcutsa kaldır
    if ip route show | grep -q "$VPN_SUBNET via $VPN_IP"; then
        sudo ip route del $VPN_SUBNET via $VPN_IP dev $VPN_ARAYUZ
        iyi rota kaldırıldı
    fi

    # ? Süreç çalışıyorsa sonlandır
    if ps -p $VPN_PID > /dev/null; then
        sudo kill $VPN_PID
        iyi vpn kapatıldı
    fi
    echo
}

# ? CTRL+C basıldığında temizlik fonksiyonunu çalıştır
trap temizlik SIGINT SIGTERM

# ? Scripti süreç sonlanana kadar çalıştır
wait $VPN_PID
