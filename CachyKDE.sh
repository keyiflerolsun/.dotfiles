#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# * set -e yok: düşen komut KekikStil'de uyarı olur, kurulum sürer. pipefail borunun düşen ucunu gizlemez.
set -o pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# ? Sistem güncellemesi
guncelleme() {
    sudo pacman -Syu --noconfirm
}

# ? Pacman paketleri
pacman_kur() {
    # Gruplar yalnız okunurluk için (satır devamı "\" arasına yorum yazılamaz, dizi bu yüzden)
    pacman_paketleri=(
        # Kabuk ve komut satırı araçları
        zsh tmux fastfetch htop fzf fd zoxide bat git-delta ripgrep jq broot ncdu tree unzip aria2 rclone rsync sshpass yay pacman-contrib
        # Editörler
        vim micro
        # Masaüstü (KDE) ve ofis
        kvantum-qt5 plasma5-integration mission-center okular onlyoffice-bin xournalpp wtype
        # İnternet, iletişim ve uzak masaüstü
        brave-bin chromium telegram-desktop freedownloadmanager remmina libvncserver freerdp rustdesk
        # Ağ ve VPN
        tailscale sstp-client iperf3
        # Diller ve derleyiciler
        python uv clang gcc gcc-libs make cmake ninja shfmt shellcheck go rust npm ruby jdk-openjdk jdk17-openjdk jdk11-openjdk
        # Geliştirme araçları
        gdb valgrind github-cli sqlitebrowser wabt wasm-tools oha prettier webkit2gtk-4.1 xorg-server-xvfb
        # Yapay zekâ komut satırı araçları
        gemini-cli github-copilot-cli
        # Veritabanı
        mongodb-tools-bin mongodb-compass
        # Tersine mühendislik
        ghidra jadx perl-image-exiftool
        # Android
        android-tools scrcpy
        # Medya
        ffmpeg vlc obs-studio
        # OCR ve belge
        tesseract tesseract-data-eng tesseract-data-tur tesseract-data-fra leptonica antiword
    )
    paket_kur sudo pacman -S --needed --noconfirm -- "${pacman_paketleri[@]}"

    # * TailScale (paketi depoda; oturum: `sudo tailscale up --ssh`)
    sudo systemctl enable --now tailscaled

    # * Ruby: colorls
    if ! gem list -i colorls > /dev/null 2>&1; then
        gem install colorls
    fi

    # * Bakım: eski paket dosyaları haftada bir silinir; btrfs kökte ayda bir bozuk blok taranır
    sudo systemctl enable --now paccache.timer
    if [[ $(findmnt -no FSTYPE /) == btrfs ]]; then sudo systemctl enable --now btrfs-scrub@-.timer; fi
}

# ? Batarya Optimizasyonu
batarya() {
    if ! compgen -G '/sys/class/power_supply/BAT*' > /dev/null; then
        echo "pil yok, atlandı"
        return
    fi

    # * Acpi Call
    sudo pacman -S --needed --noconfirm acpi_call-dkms
    sudo modprobe acpi_call || true
    echo "acpi_call" | sudo tee /etc/modules-load.d/acpi_call.conf > /dev/null

    # * TLP
    sudo pacman -S --needed --noconfirm tlp tlp-rdw
    sudo systemctl disable --now power-profiles-daemon.service || true
    sudo systemctl mask power-profiles-daemon.service
    sudo systemctl enable --now tlp.service
    sudo tlp-stat -s
}

# ? Aur
aur_kur() {
    aur_paketleri=(
        # Editör ve IDE
        visual-studio-code-bin antigravity antigravity-cli antigravity-ide
        # Android SDK ve Flutter
        android-sdk android-sdk-build-tools android-sdk-cmdline-tools-latest android-sdk-platform-tools android-emulator flutter-bin
        # Tersine mühendislik ve trafik inceleme
        blutter-git httptoolkit-bin
        # Masaüstü, uzak erişim ve yazı tipleri
        anydesk-bin ttf-ms-fonts
        # Dosya sistemi ve belge
        unionfs-fuse wkhtmltopdf-bin
    )
    paket_kur yay -S --needed --noconfirm -- "${aur_paketleri[@]}"
    yay -Scc --noconfirm
    yay -Yc --noconfirm
}

uv_npm() {
    # * uv araçları
    uv tool install py-spy
    uv tool install gdtoolkit
    uv tool install reflutter
    # uv tool install frida-tools
    # uv tool install mitmproxy

    # * npm araçları: depoda olmayanlar (copilot, gemini, prettier, oha, wasm-tools pacman'da); npm öneki /usr, bu yüzden sudo
    sudo npm install -g terser webcrack deobfuscator
}

DOTS=$(mktemp -d)
temizlik() { rm -rf "$DOTS"; }

# ? Dotfiles: .zshrc, tmux, vim, gdb, yazı tipleri (Nerd Font), mpv, easyeffects, Plasma paneli, Kekik teması
# * /etc ev dizinine kopyalanmaz; NetworkManager bağlantıları makineye özgüdür, kopyalanmaz
ayar_dosyalari() {
    if ! git clone --depth 1 https://github.com/keyiflerolsun/.dotfiles.git "$DOTS"; then
        echo "dotfiles deposu klonlanamadı; internet bağlantısını denetleyip betiği yeniden çalıştırın" >&2
        exit 1
    fi
    # * İçeriği değişen dosyaların eski hâli ev dizininde dotfiles-yedek-* altına alınır (KDE.sh'nin yedeği bu kopyadan sonra kalırdı)
    # * KDE ayarlarını KDE.sh yazar: burada kopyalansa kullanıcının ayarı birleştirilmeden ezilirdi
    eval "$(sed -n '/^AYAR=(/,/)$/p' "$DOTS/KDE.sh")"
    rsync -ac --exclude=/etc --exclude=/.termux --exclude=/README.md --exclude='/.local/share/konsole/*.profile' "${AYAR[@]/#/--exclude=/.config/}" --backup --backup-dir="$HOME/dotfiles-yedek-$(date +%Y%m%d-%H%M%S)" "$DOTS/.dots/" ~/
    # * Dosya dizini (baloofilerc): CachyOS onu kapalı getirir, ayar tek başına servisi açmaz
    systemctl --user enable --now kde-baloo.service
    # * EasyEffects ön ayarları kernel dosyasını tam yolla ister
    sed -i "s#/home/keyiflerolsun#$HOME#g" ~/.config/easyeffects/output/*.json
    # * tlp.conf ThinkPad T14 Gen 5 için yazıldı, başka cihazda TLP kendi ayarıyla kalır
    if grep -qs 'ThinkPad T14 Gen 5' /sys/class/dmi/id/product_{version,family}; then
        sudo cp "$DOTS/.dots/etc/tlp.conf" /etc/tlp.conf
        sudo rm -f /etc/tlp.conf.pacnew
        sudo tlp start
    fi
}

# ? Kabuk: Oh My Zsh ve eklentileri, Vim eklentileri, dil sunucusu, git (ortak betik; kabuk dotfile'larını da aynı içerikle yazar)
kabuk_ortami() {
    bash "$DOTS/Kabuk.sh"
    # * CachyOS'ta varsayılan kabuk fish
    sudo chsh -s /usr/bin/zsh "$USER"
}

# ? Kekik KDE: tema paketleri, yazı tipi önbelleği, panel ve kısayollar (ortak betik; dağıtımdan bağımsız)
kekik_kde() {
    bash "$DOTS/KDE.sh"
}

# ? Espanso (yapılandırma dotfiles'tan geldi)
# * Hazır derlenmiş paket: kaynaktan derlemek çok uzun sürüyor. İstediği eski wxWidgets kitaplıkları önce kurulur
espanso_kur() {
    (cd "$DOTS/for_espanso" && makepkg -si --needed --noconfirm)
    yay -S --needed --noconfirm espanso-wayland-bin
    espanso service register
    systemctl --user enable --now espanso.service
}

# ? Parmak izi: fprintd'yi ve sudo'daki pam_fprintd satırını CachyOS'un chwd aracı okuyucu varsa kendisi kurar
# * Buradan yalnız KDE yönetici pencereleri (polkit) eklenir; paket dosyası /usr/lib'de kalır, kopyası /etc'de
parmak_izi() {
    if pacman -Q fprintd > /dev/null 2>&1; then
        [ -f /etc/pam.d/polkit-1 ] || sudo cp /usr/lib/pam.d/polkit-1 /etc/pam.d/polkit-1
        grep -q pam_fprintd /etc/pam.d/polkit-1 || sudo sed -i '2i auth sufficient pam_fprintd.so' /etc/pam.d/polkit-1
    fi
}

# ? Beszel ajanı
# * Hub'da "Sistem ekle" komutunu kopyalayıp çalıştırın

# ? Docker
docker_kur() {
    sudo pacman -S --needed --noconfirm docker docker-compose docker-buildx
    sudo systemctl enable --now docker.service
    sudo usermod -aG docker "$USER"
}

kurulum "kekik cachyos" "masaüstü" 11
sudo_ac
adim "Sistem güncellemesi" guncelleme
adim "Pacman paketleri" pacman_kur
adim "Batarya" batarya
adim "AUR paketleri" aur_kur
adim "uv ve npm araçları" uv_npm
adim "Ayar dosyaları" ayar_dosyalari
adim "Kabuk ortamı" kabuk_ortami
adim "Kekik KDE" kekik_kde
adim "Espanso" espanso_kur
adim "Parmak izi" parmak_izi
adim "Docker" docker_kur
bitti
# * Kayıt okuyucunun içinde tutulur (match-on-chip), her kurulumda elle yapılır
pacman -Q fprintd > /dev/null 2>&1 && bilgi "parmak izi" "fprintd-enroll -f right-index-finger && fprintd-enroll -f left-index-finger"
bilgi tailscale "sudo tailscale up --ssh"
bilgi sırada "oturumu kapatıp aç: zsh, docker grubu ve kısayollar o zaman geçer"
