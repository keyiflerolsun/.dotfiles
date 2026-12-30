# Zapret yönetimi (CachyOS): kurulum kur.sh'de, durum ve erişim testi durum.sh'de, çıktı stili .dots/.local/lib/KekikStil.sh'de.
SHELL         := /bin/bash
.SHELLFLAGS   := -euo pipefail -c
.DEFAULT_GOAL := help
STIL          := source ../../.dots/.local/lib/KekikStil.sh

help:
	@$(STIL)
	baslik "zapret" "CachyOS · Türk Telekom · Tailscale" "$$(servis_kapsulu zapret)"
	hedefler Makefile

##@ KURULUM
setup: ## İndirir, /opt/zapret'e kurar; servis (varsayılan kapalı) ve DNS
	@./kur.sh

sync: ## Yalnız ayarı, istisnayı ve DNS'i uygular
	@$(STIL)
	baslik "zapret" "ayar uygulanıyor"
	sudo install -m 644 config /opt/zapret/config
	sudo install -m 644 hosts-user-exclude.txt /opt/zapret/ipset/zapret-hosts-user-exclude.txt
	sudo install -Dm 644 10-cloudflare-dot.conf /etc/systemd/resolved.conf.d/10-cloudflare-dot.conf
	sudo systemctl restart systemd-resolved
	sudo systemctl try-restart zapret
	printf '\n  %s\n\n' "$$(servis_kapsulu zapret)"

uninstall: ## Servisi, /opt/zapret'i ve DNS ayarını kaldırır
	@$(STIL)
	baslik "zapret" "kaldırılıyor"
	sudo systemctl disable --now zapret 2>/dev/null || true
	sudo rm -rf /opt/zapret /etc/systemd/system/zapret.service /etc/systemd/resolved.conf.d/10-cloudflare-dot.conf
	sudo systemctl daemon-reload
	sudo systemctl restart systemd-resolved
	iyi zapret "servis, /opt/zapret ve DNS ayarı kaldırıldı"
	echo

##@ SERVİS
start: ## Başlatır
stop: ## Durdurur; nftables kuralları silinir
restart: ## Yeniden başlatır
start stop restart:
	@$(STIL)
	sudo systemctl $@ zapret
	printf '\n  %s\n\n' "$$(servis_kapsulu zapret)"

##@ İZLEME
status: ## Sistem durumu ve engelli sitelere erişim
	@./durum.sh

logs: ## Son 50 servis günlüğü
	@journalctl -u zapret -n 50 --no-pager --output=short-iso

blockcheck: ## Engel değişince yeni strateji arar
	@sudo /opt/zapret/blockcheck.sh

.ONESHELL:
.PHONY: help setup sync start stop restart status logs blockcheck uninstall
