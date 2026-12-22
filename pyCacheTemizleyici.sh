#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Bulunulan dizinin altındaki Python önbelleklerini (__pycache__, .pyc, .pyo) siler; boşluklu yollarda da çalışır.
# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/stil.sh" 2>/dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/.dots/.local/lib/stil.sh || cat ~/.local/lib/stil.sh) \
    || { echo "stil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1; }
eval "$STIL"

baslik "python önbelleği" "${PWD/#"$HOME"/\~}"
echo
iyi silindi "$(find . \( -name __pycache__ -o -name '*.py[co]' \) -prune -print -exec rm -rf {} + | wc -l) öğe"
echo
