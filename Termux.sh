#!/data/data/com.termux/files/usr/bin/bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Termux Kurulum Paketi

# ! F-Droid üzerinden indirdikten sonra elle yükseltin ve kurulum komutunu girin!

# Yüklemek İçin: `curl https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Termux.sh | bash`

# * set -e yok: düşen komut KekikStil'de uyarı olur, kurulum sürer. pipefail borunun düşen ucunu gizlemez.
set -o pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# ? Güncelleme
guncelleme() {
    # * Paketle gelen ayar dosyası değiştiyse soru sorulmaz, elle değişen korunur
    pkg update -y && apt -o Dpkg::Options::=--force-confold full-upgrade -y
}

# ? Paketler
paketler() {
    # * Temel: ağ, git, kabuk, SSH
    paket_kur apt install -y -- wget curl git zsh htop
    paket_kur apt install -y -- openssl openssh
    paket_kur pkg install -y -- proot resolv-conf iproute2
    # * Kabuk araçları (.zshrc ve tmux bunları bekler)
    paket_kur apt install -y -- fastfetch tmux fzf fd bat git-delta zoxide jq ffmpeg
    # * Editörler
    paket_kur apt install -y -- vim ripgrep micro
    # * Diller
    paket_kur apt install -y -- ruby rust python uv
    # * Derleme araç zinciri ve yerel kütüphaneler (Termux'ta wheel'i olmayan Python paketleri kaynaktan derlenir)
    paket_kur pkg install -y -- build-essential clang make pkg-config
    paket_kur pkg install -y -- libffi libxslt libxml2 libcrypt
    paket_kur pkg install -y -- libgmp libmpc libmpfr
    paket_kur pkg install -y -- libjpeg-turbo libpng
    # * Hazır derlenmiş Python paketleri (Termux deposundan)
    paket_kur pkg install -y -- python-numpy python-cryptography
    # * OpenCV ana depoda değil, x11-repo deposunda
    paket_kur pkg install -y -- x11-repo
    paket_kur pkg install -y -- opencv-python
    # * Android köprüsü (termux-* komutları)
    paket_kur apt install -y -- termux-api
}

# ? uv araçları
uv_ve_colorls() {
    # Kütüphaneler (Kekik, KekikSpatula, pandas) projede uv ile; burada yalnız komut satırı araçları
    export CFLAGS="-Wno-deprecated-declarations -Wno-unreachable-code"
    export CARGO_BUILD_TARGET=aarch64-linux-android
    uv tool install scrapy
    uv tool install bpython

    # * Ruby: colorls
    gem install colorls
}

# ? Kabuk ortamı: Oh My Zsh, zsh/tmux/Vim dotfile'ları, Vim eklentileri, git (ortak betik)
kabuk_ortami() {
    curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Kabuk.sh | bash
    # * Termux'ta sudo yok, kullanıcı kendi kabuğunu seçer
    chsh -s zsh
}

# ? Nerd Font (depodaki JetBrainsMono, Termux'un tek yazı tipi dosyası), Kekik paleti; tuş satırı Termux'un kendi varsayılanıdır
gorunum() {
    local ham=https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots
    mkdir -p ~/.termux \
        && curl -fL "$ham/.local/share/fonts/JetBrainsMonoNerdFontMono-Regular.ttf" -o ~/.termux/font.ttf \
        && curl -fsSL "$ham/.termux/colors.properties" -o ~/.termux/colors.properties \
        && termux-reload-settings
}

kurulum "kekik termux" "Android" 5
adim "Güncelleme" guncelleme
adim "Paketler" paketler
adim "uv araçları ve colorls" uv_ve_colorls
adim "Kabuk ortamı" kabuk_ortami
adim "Yazı tipi ve renkler" gorunum
bitti

# ? Depolama izni en sonda: Android izin penceresi açar; klasör varsa izin verilmiştir, yeniden sormak hata döner
[[ -d ~/storage ]] || termux-setup-storage
