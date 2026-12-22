# Zapret yönetimi (CachyOS): kurulum kur.sh'de, durum ve erişim testi durum.sh'de, çıktı stili .dots/.local/lib/stil.sh'de.
SHELL         := /bin/bash
.SHELLFLAGS   := -euo pipefail -c
.DEFAULT_GOAL := help
STIL          := source ../../.dots/.local/lib/stil.sh

help:
	@$(STIL)
	baslik "zapret" "CachyOS · Türk Telekom · Tailscale" "$$(servis_kapsulu zapret)"
	bolum "KURULUM"
	komut setup      "İndirir, /opt/zapret'e kurar; servis ve DNS"
	komut sync       "Yalnız ayarı, istisnayı ve DNS'i uygular"
	komut uninstall  "Servisi, /opt/zapret'i ve DNS ayarını kaldırır"
	bolum "SERVİS"
	komut start      "Başlatır"
	komut stop       "Durdurur; nftables kuralları silinir"
	komut restart    "Yeniden başlatır"
	bolum "İZLEME"
	komut status     "Sistem durumu ve engelli sitelere erişim"
	komut logs       "Son 50 servis günlüğü"
	komut blockcheck "Engel değişince yeni strateji arar"
	echo

setup:
	@./kur.sh

sync:
	@$(STIL)
	baslik "zapret" "ayar uygulanıyor"
	sudo install -m 644 config /opt/zapret/config
	sudo install -m 644 hosts-user-exclude.txt /opt/zapret/ipset/zapret-hosts-user-exclude.txt
	sudo install -Dm 644 10-cloudflare-dot.conf /etc/systemd/resolved.conf.d/10-cloudflare-dot.conf
	sudo systemctl restart systemd-resolved zapret
	printf '\n  %s\n\n' "$$(servis_kapsulu zapret)"

start stop restart:
	@$(STIL)
	sudo systemctl $@ zapret
	printf '\n  %s\n\n' "$$(servis_kapsulu zapret)"

status:
	@./durum.sh

logs:
	@journalctl -u zapret -n 50 --no-pager --output=short-iso

blockcheck:
	@sudo /opt/zapret/blockcheck.sh

uninstall:
	@$(STIL)
	baslik "zapret" "kaldırılıyor"
	sudo systemctl disable --now zapret 2>/dev/null || true
	sudo rm -rf /opt/zapret /etc/systemd/system/zapret.service /etc/systemd/resolved.conf.d/10-cloudflare-dot.conf
	sudo systemctl daemon-reload
	sudo systemctl restart systemd-resolved
	iyi zapret "servis, /opt/zapret ve DNS ayarı kaldırıldı"
	echo

.ONESHELL:
.PHONY: help setup sync start stop restart status logs blockcheck uninstall
