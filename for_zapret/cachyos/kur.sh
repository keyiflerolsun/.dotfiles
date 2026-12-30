#!/usr/bin/env bash
# Zapret'i CachyOS'a kurar ya da depodaki ayarla yeniden kurar (Türk Telekom DPI'ı, Tailscale ve Docker dokunulmaz).
# Kaynak depoya konmaz: sabit sürüm GitHub'dan indirilir, sha256 tutmazsa kurulum durur.
set -euo pipefail
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"

SURUM="v72.13"
SHA256="25c74e6c5f48963fa244c2955e76694a07c39447245a0457e2efdc74b3317e68"
BURASI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HEDEF="/opt/zapret"
source "$BURASI/../../.dots/.local/lib/KekikStil.sh"

GECICI=$(mktemp -d)
temizlik() { rm -rf "$GECICI"; }

indir() {
    curl -fsSL -o "$GECICI/zapret.tar.gz" "https://github.com/bol-van/zapret/releases/download/$SURUM/zapret-$SURUM.tar.gz"
    echo "$SHA256  $GECICI/zapret.tar.gz" | sha256sum -c --quiet
    tar -xzf "$GECICI/zapret.tar.gz" -C "$GECICI"
}

yerlestir() {
    systemctl stop zapret 2> /dev/null || true
    rm -rf "$HEDEF"
    mv "$GECICI/zapret-$SURUM" "$HEDEF"
    "$HEDEF/install_bin.sh" > /dev/null
    install -m 644 "$BURASI/config" "$HEDEF/config"
    install -m 644 "$BURASI/hosts-user-exclude.txt" "$HEDEF/ipset/zapret-hosts-user-exclude.txt"
}

servis() {
    install -m 644 "$HEDEF/init.d/systemd/zapret.service" /etc/systemd/system/zapret.service
    systemctl daemon-reload
    # Varsayılan kapalı kalır; gerektiğinde `make start` ile açılır
    systemctl disable --now zapret 2> /dev/null || true
}

# * MagicDNS'i bozmamak için Domains=~. yok, DoT opportunistic
dns() {
    install -Dm 644 "$BURASI/10-cloudflare-dot.conf" /etc/systemd/resolved.conf.d/10-cloudflare-dot.conf
    systemctl restart systemd-resolved
}

kurulum "zapret" "$SURUM" 4
adim "İndirme ve doğrulama" indir
adim "$HEDEF" yerlestir
adim "systemd servisi" servis
adim "Cloudflare DNS-over-TLS" dns
bitti
bilgi kullanim "make start · make status"
