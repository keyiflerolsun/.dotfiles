# Depodan elle koşulanlar; sıfır makinenin kurulum komutları README'de. Çıktı stili .dots/.local/lib/KekikStil.sh'de.
SHELL         := /bin/bash
.SHELLFLAGS   := -euo pipefail -c
.DEFAULT_GOAL := help
STIL          := source .dots/.local/lib/KekikStil.sh

help:
	@$(STIL)
	baslik "dotfiles" "kabuk, masaüstü ve sunucu ayarları"
	hedefler Makefile

##@ BU BİLGİSAYAR
desktop: ## CachyOS KDE masaüstünü kurar ya da günceller
	@bash CachyKDE.sh

kde: ## Yalnız Kekik KDE teması, panel ve kısayollar
	@bash KDE.sh

kde-diff: ## make kde'nin değiştireceği ayarları gösterir, yazmaz
	@bash KDE.sh -n

shell: ## Yalnız zsh, tmux ve Vim ayarları
	@bash Kabuk.sh

##@ SUNUCU
diff: ## Eklenti, uv ve sunucu farkını gösterir: make diff [host=<sunucu>]
	@./Esitle.sh $(host)

sync: ## Eklentileri ve uv'yi günceller, farkı sunucuya yazar: make sync [host=<sunucu>]
	@./Esitle.sh -y $(host)

##@ ARAÇLAR
ping: ## Servis ve oyun sunucularına gecikme
	@./ping.sh

ram: ## Bellek modülleri ve kullanım
	@.dots/.local/bin/ram

phone: ## Telefon ekranını kablosuz açar (scrcpy)
	@bash scrcpy_baslat.sh

zapret: ## Engel aşma komutları (for_zapret/cachyos)
	@$(MAKE) --no-print-directory -C for_zapret/cachyos

preview: ## README ve tema önizleme resimlerini yeniden çeker (Plasma 6)
	@bash tests/preview.sh yaz

test: ## Betik testleri
	@for t in tests/*_test.py; do python3 "$$t"; done

.ONESHELL:
.PHONY: help desktop kde kde-diff shell diff sync ping ram phone zapret preview test
