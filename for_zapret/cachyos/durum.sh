#!/usr/bin/env bash
# Zapret servisinin, nfqws'in, nftables kurallarının, Tailscale'in ve DNS'in durumunu; engelli sitelere erişimi gösterir.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../../.dots/.local/lib/KekikStil.sh"

baslik "zapret" "durum" "$(servis_kapsulu zapret)"

bolum "SİSTEM"
pgrep -x nfqws > /dev/null && iyi nfqws "PID $(pgrep -x nfqws | paste -sd, -)" || kotu nfqws "çalışmıyor; günlük: make logs"
if ! sudo -v 2> /dev/null; then
    uyari nftables "okunamadı: sudo gerekir"
elif kural=$(sudo nft list table inet zapret 2> /dev/null); then
    iyi nftables "$(grep -c 'queue ' <<< "$kural") queue kuralı"
else
    kotu nftables "inet zapret tablosu yok"
fi
tailscale status > /dev/null 2>&1 && iyi Tailscale "$(tailscale ip -4 | head -n1)" || uyari Tailscale "bağlı değil"
# * Tailscale açıkken tailscale0'ın ~. alanı bütün sorguları alır; genel Cloudflare ayarı yalnız Tailscale yokken devreye girer
baglanti=$(resolvectl query -4 discord.com 2> /dev/null | grep -om1 'link: [^ ]*' | cut -d' ' -f2)
nextdns=$(curl -sL --max-time 5 https://test.nextdns.io 2> /dev/null)
if [[ $nextdns == *'"status": "ok"'* ]]; then
    iyi DNS "NextDNS $(grep -oP '"protocol": "\K[^"]+' <<< "$nextdns") · ${baglanti:-?}"
else
    uyari DNS "NextDNS değil: ${baglanti:-?} · $(resolvectl status | awk '/Current DNS Server:/ {print $4; exit}')"
fi

# * Türkiye'de engelli siteler: açılıyorsa DPI aşılıyor
bolum "ERİŞİM"
dene() {
    local ham kod sure
    # * -sS İngilizce curl metnini ekrana taşır; düşüşte kısa Türkçe, sürede virgül ve sn
    if ! ham=$(curl "$1" -o /dev/null -s -w '%{http_code} %{time_total}' --max-time 6 "$2" 2> /dev/null); then
        kotu "$3" "erişilemedi"
        return
    fi
    kod=${ham%% *}
    sure=$(LC_ALL=C awk -v t="${ham#* }" 'BEGIN { printf "%.1f", t + 0 }')
    sure=${sure/./,}
    [[ $kod =~ ^[234] ]] && iyi "$3" "$kod · $sure sn" || kotu "$3" "$kod · $sure sn"
}
dene -4 https://discord.com "Discord"
dene -4 https://www.roblox.com "Roblox"
dene -4 https://www.torproject.org "Tor IPv4"
dene -6 https://www.torproject.org "Tor IPv6"
echo
