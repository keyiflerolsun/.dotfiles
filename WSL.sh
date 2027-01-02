#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# WSL Debian Temel Kurulum Paketi

# Yüklemek İçin: `curl https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/WSL.sh | bash`

# * set -e yok: düşen komut KekikStil'de uyarı olur, kurulum sürer. pipefail borunun düşen ucunu gizlemez.
set -o pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# * Soru penceresi günlüğe düşüp kurulumu bekletmesin: paket soruları varsayılanla geçilir, elle değişen ayar dosyası korunur
apt_() { sudo env DEBIAN_FRONTEND=noninteractive apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@"; }

# ? Güncelleme
guncelleme() {
    apt_ update && apt_ upgrade && apt_ dist-upgrade
}

paketler() {
    # ? Paketler
    # * Temel: ağ, git, kabuk
    paket_kur apt_ install -- wget curl git zsh htop
    # * Kabuk araçları (Debian'da fdfind/batcat; .zshrc batcat'i tanır)
    paket_kur apt_ install -- fzf fd-find bat git-delta zoxide tmux jq ffmpeg
    # * fastfetch Debian 13'te var, 12'de yok; neofetch Debian 13'te yok
    apt_ install fastfetch || paket_kur apt_ install -- neofetch
    # * Editörler (xclip/xsel: micro'nun pano desteği; clangd: vim'de C dil sunucusu)
    paket_kur apt_ install -- vim ripgrep clangd micro xclip xsel
    # * Python (venv: vim dil sunucusu kurulumu için; tk: tkinter)
    paket_kur apt_ install -- python3-dev python3-venv python3-tk
    # * Ruby ve derleyici (colorls için)
    paket_kur apt_ install -- ruby ruby-dev build-essential

    # ? fd: Debian'daki fdfind adını fd olarak bağla
    mkdir -p ~/.local/bin && ln -sf /usr/bin/fdfind ~/.local/bin/fd
}

uv_ve_colorls() {
    # ? uv (pip kullanılmıyor; yt/mp3 alias'ları uvx ile çalışır)
    curl -LsSf https://astral.sh/uv/install.sh | sh

    # ? Ruby: colorls
    sudo gem install colorls
}

# ? Docker (Debian'da "docker" paketi bir pencere yöneticisi aracıdır; motor docker.io)
# * systemctl için WSL'de systemd açık olmalı (aşağıdaki wsl.conf; etkisi `wsl --shutdown` sonrası)
docker_kur() {
    apt_ install docker.io docker-compose
    sudo systemctl start docker.service
    sudo systemctl enable docker.service
    sudo usermod -aG docker "$USER"
}

# ? WSL: /etc/hostname her açılışta yeniden yazılır; ad ve systemd wsl.conf'tan
wsl_ayari() {
    printf '[boot]\nsystemd = true\n\n[network]\nhostname = KekikAkademi\n' | sudo tee /etc/wsl.conf > /dev/null
}

kabuk_ortami() {
    # ? Kabuk ortamı: Oh My Zsh, zsh/tmux/Vim dotfile'ları, Vim eklentileri, git (ortak betik)
    curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Kabuk.sh | bash

    # ? Makineye özgü kabuk ayarları .zshrc.local'a (ortak .zshrc her cihazda aynı kalır)
    # * DISPLAY: tkinter penceresi Windows'taki X sunucusuna (Xming) gider
    grep -qs DISPLAY ~/.zshrc.local || printf 'export DISPLAY=:0\nulimit -n 4096\n' >> ~/.zshrc.local
}

# ? Varsayılan kabuk zsh en sonda: araya girerse betiğin kalanı zsh kapanana dek çalışmaz
varsayilan_kabuk() {
    sudo chsh -s "$(which zsh)" "$USER"

    # usermod -aG sudo keyiflerolsun
}

kurulum "kekik wsl" "Debian" 7
sudo_ac
adim "Sistem güncellemesi" guncelleme
adim "Paketler" paketler
adim "uv ve colorls" uv_ve_colorls
adim "Docker" docker_kur
adim "WSL ayarı" wsl_ayari
adim "Kabuk ortamı" kabuk_ortami
adim "Varsayılan kabuk" varsayilan_kabuk
bitti
bilgi sırada "Windows'ta \`wsl --shutdown\`: systemd ve zsh yeni açılışta gelir"
