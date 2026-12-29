#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Kekik KDE: tema (GTK dahil), yazı tipleri, imleç, panel yerleşimi, kısayollar ve KDE ayarları; dağıtımdan bağımsız (Arch, Debian/Ubuntu, Fedora, openSUSE).
# Gerekenler: KDE Plasma 6 ve sudo. Değişen ayarların eski hâli ev dizinine kde-yedek-*.tar.gz olarak alınır.

# Yüklemek İçin: `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/KDE.sh | bash`

set -euo pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# * Soru penceresi günlüğe düşüp kurulumu bekletmesin: paket soruları varsayılanla geçilir, elle değişen ayar dosyası korunur
apt_() { sudo env DEBIAN_FRONTEND=noninteractive apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@"; }

command -v kwriteconfig6 > /dev/null || {
    kotu "KDE Plasma 6" "bulunamadı (kwriteconfig6 yok)" >&2; exit 1
}

GECICI=$(mktemp -d)
temizlik() { rm -rf "$GECICI"; }

# ? Paketler: Kvantum, Papirus, Yakuake; Arch'ta imleç, bulanıklık efekti ve klasör rengi aracı da
# * Paket adı dağıtıma göre değişir; eksik paket kurulumu durdurmaz, tema o parçada KDE varsayılanına düşer
paketler() {
    if command -v pacman > /dev/null; then
        sudo pacman -S --needed --noconfirm git rsync kvantum papirus-icon-theme capitaine-cursors yakuake appmenu-gtk-module noto-fonts-emoji || uyar "pacman paketleri kurulamadı"
        for aur in paru yay; do
            if command -v $aur > /dev/null; then
                $aur -S --needed --noconfirm kwin-effects-better-blur-dx papirus-folders || uyar "AUR paketleri kurulamadı"
                break
            fi
        done
    elif command -v apt-get > /dev/null; then
        { apt_ update && apt_ install git rsync curl zstd qt6-style-kvantum papirus-icon-theme yakuake appmenu-gtk-module-common appmenu-gtk3-module fonts-noto-color-emoji; } || uyar "apt paketleri kurulamadı"
    elif command -v dnf > /dev/null; then
        sudo dnf install -y git rsync curl zstd kvantum papirus-icon-theme yakuake google-noto-emoji-color-fonts || uyar "dnf paketleri kurulamadı"
    elif command -v zypper > /dev/null; then
        sudo zypper -n in git rsync curl zstd kvantum-qt6 papirus-icon-theme yakuake noto-coloremoji-fonts || uyar "zypper paketleri kurulamadı"
    else
        uyar "paket yöneticisi tanınmadı; Kvantum, Papirus ve Yakuake elle kurulmalı"
    fi
}

# ? Kaynak: depodan koşulursa yanındaki .dots, `curl | bash` ile koşulursa shallow clone
kaynak() {
    KAYNAK=$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" && pwd)
    if [[ ! -d $KAYNAK/.dots/.local/share/plasma/look-and-feel/Kekik ]]; then
        KAYNAK=$GECICI/dotfiles
        git clone -q --depth 1 https://github.com/keyiflerolsun/.dotfiles.git "$KAYNAK"
    fi
    D=$KAYNAK/.dots
}

AYAR=(kdedefaults kdeglobals kwinrc kglobalshortcutsrc kcminputrc ksplashrc plasmarc plasmashellrc kscreenlockerrc
    plasma-org.kde.plasma.desktop-appletsrc konsolerc yakuakerc dolphinrc kiorc Kvantum fontconfig
    krunnerrc autostart/org.kde.yakuake.desktop)
VERI=(color-schemes/Kekik.colors aurorae/themes/Kekik plasma/desktoptheme/Kekik plasma/look-and-feel/Kekik plasma/plasmoids
    wallpapers/Kekik konsole yakuake/skins/Kekik icons/hicolor/scalable/apps/kekik.svg)

# ? Yedek: üzerine yazılacak var olan ayarlar
yedek() {
    YEDEK=~/kde-yedek-$(date +%Y%m%d-%H%M%S).tar.gz
    VAR=()
    for f in "${AYAR[@]}"; do [[ -e ~/.config/$f ]] && VAR+=(".config/$f"); done
    for v in "${VERI[@]}"; do [[ -e ~/.local/share/$v ]] && VAR+=(".local/share/$v"); done
    [[ -e ~/.themes/Kekik ]] && VAR+=(".themes/Kekik")
    if ((${#VAR[@]})); then tar -czf "$YEDEK" -C ~ "${VAR[@]}"; else YEDEK=''; fi
}

# ? Ekran sayısı Plasma'nın kendi sayımıdır (yansıtılan ekran bir sayılır); Plasma kapalıysa takılı ekranlar, okunamazsa bir
ekran_sayisi() {
    local n
    n=$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'print(screenCount)' 2> /dev/null | tr -dc 0-9) || true
    [[ -n $n ]] || n=$(cat /sys/class/drm/*/status 2> /dev/null | grep -cx connected) || true
    ((n > 0)) || n=1
    echo "$n"
}

# ? Depodaki yerleşim üç ekranlıdır: olmayan ekranın masaüstü ve panelleri silinir, yoksa var olan ekrana üst üste biner
ekranlara_uyarla() {
    local f yerlesim=~/.config/plasma-org.kde.plasma.desktop-appletsrc
    cp "$yerlesim" "$GECICI/yerlesim"
    for f in "$yerlesim" ~/.config/plasmashellrc; do
        awk -v n="$1" '
            /^\[/ { split($0, a, /[][]+/) }
            NR == FNR { if (/^\[Containments\]\[[0-9]+\]$/) id = a[3]; else if (/^\[/) id = ""
                        if (id != "" && sub(/^lastScreen=/, "") && $0 + 0 >= n) sil[id]
                        next }
            /^\[/ { no = a[3]; sub(/^Panel /, "", no); atla = (a[2] == "Containments" || a[2] == "PlasmaViews") && no in sil }
            !atla' "$GECICI/yerlesim" "$f" > "$f.yeni"
        mv "$f.yeni" "$f"
    done
}

# ? Panel: plasmashell kapanırken yerleşimi diske yazar; kopyadan önce durur, sonra açılır
kopya() {
    EKRAN=$(ekran_sayisi)
    CANLI=0
    if pgrep -x plasmashell > /dev/null; then
        CANLI=1
        systemctl --user stop plasma-plasmashell 2> /dev/null || kquitapp6 plasmashell 2> /dev/null || true
        while pgrep -x plasmashell > /dev/null; do sleep 0.5; done
    fi

    mkdir -p ~/.config
    for f in "${AYAR[@]}"; do
        mkdir -p ~/.config/"$(dirname "$f")" && rsync -a "$D/.config/$f" ~/.config/"$(dirname "$f")"/
    done
    for v in "${VERI[@]}"; do
        mkdir -p ~/.local/share/"$(dirname "$v")" && rsync -a "$D/.local/share/$v" ~/.local/share/"$(dirname "$v")"/
    done
    mkdir -p ~/.themes && rsync -a --delete "$D/.themes/Kekik/" ~/.themes/Kekik/
    ekranlara_uyarla "$EKRAN"
}

# ? Yazı tipleri: Konsole'un JetBrainsMono Nerd Font'u; sistem paketi varsa depodaki kopya atlanır
yazi_tipleri() {
    local haric=()
    if [[ -f /usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf ]]; then
        haric=(--exclude='JetBrainsMonoNerdFont*')
    fi
    mkdir -p ~/.local/share/fonts && rsync -a "${haric[@]}" "$D/.local/share/fonts/" ~/.local/share/fonts/
    fc-cache -f || uyar "yazı tipi önbelleği yenilenemedi (fc-cache)"
}

# ? Kopyalanan ayarları bu kullanıcıya ve makineye uyarla
uyarla() {
    # * Depodaki kullanıcı adı oturumunkiyle değişir: panel başlığının pencere yokken gösterdiği ad ve Konsole profili
    KUL=$(id -un)
    PROFIL=~/.local/share/konsole/$KUL.profile
    if [[ $KUL != keyiflerolsun ]]; then
        mv ~/.local/share/konsole/keyiflerolsun.profile "$PROFIL"
        sed -i "s#^Name=keyiflerolsun\$#Name=$KUL#" "$PROFIL"
        sed -i "s#^DefaultProfile=keyiflerolsun\.profile\$#DefaultProfile=$KUL.profile#" ~/.config/konsolerc
        sed -i "s#^altTxt=keyiflerolsun\$#altTxt=$KUL#" ~/.config/plasma-org.kde.plasma.desktop-appletsrc
    fi

    # * Konsole profili zsh açar; zsh ya da .zshrc yoksa kullanıcının kendi kabuğu yazılır (ayarsız zsh kurulum sihirbazına düşer)
    if [[ ! -x /bin/zsh || ! -f ~/.zshrc ]]; then
        KABUK=$(getent passwd "$KUL" | cut -d: -f7)
        sed -i "s#^Command=/bin/zsh\$#Command=${KABUK:-/bin/bash}#" "$PROFIL"
    fi

    # * Ayarlardaki ev dizini yolu bu kullanıcınınkiyle değişir; dosyası olmayan duvar kâğıdı Kekik'e düşer
    KEKIK="file://$HOME/.local/share/wallpapers/Kekik/"
    for f in plasma-org.kde.plasma.desktop-appletsrc kscreenlockerrc plasmarc; do
        sed -i "s#/home/keyiflerolsun#$HOME#g" ~/.config/$f
        awk -v k="$KEKIK" '/^(Preview)?Image=file:\/\//{ i=index($0,"file://"); p=substr($0,i+7)
         if (system("test -e \"" p "\"")) { print substr($0,1,i-1) k; next } } { print }' ~/.config/$f > ~/.config/$f.yeni
        mv ~/.config/$f.yeni ~/.config/$f
    done

    # * Klasör görünümü indirme dizinini gösterir; adı sistem diline göre değişir (Downloads, İndirilenler), ayarlı değilse Downloads
    INDIRME=$(xdg-user-dir DOWNLOAD 2> /dev/null || true)
    [[ -n $INDIRME && $INDIRME != "$HOME" ]] || INDIRME=$HOME/Downloads
    mkdir -p "$INDIRME"
    sed -i "s#^url=file://$HOME/İndirilenler\$#url=file://$INDIRME#" ~/.config/plasma-org.kde.plasma.desktop-appletsrc

    # * better-blur (yalnız AUR) yoksa KWin'in kendi bulanıklığı açılır; yoksa pencereler bulanıksız kalırdı
    if ! compgen -G "/usr/lib*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" > /dev/null \
        && ! compgen -G "/usr/lib/*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" > /dev/null; then
        kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled false
        kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
    fi

    # * GTK uygulamaları Kekik GTK temasını alır (oturum yoksa da settings.ini'den)
    for v in gtk-3.0 gtk-4.0; do mkdir -p ~/.config/$v && kwriteconfig6 --file ~/.config/$v/settings.ini --group Settings --key gtk-theme-name Kekik; done
}

# ? Simgeler ve imleç
simgeler() {
    # * Papirus klasörleri gri; papirus-folders paketi yoksa betiğin kendisi kaynağından koşar
    if [[ -d /usr/share/icons/Papirus-Dark ]]; then
        PF=$(command -v papirus-folders) || {
            PF=$GECICI/papirus-folders
            curl -fsSL https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/master/papirus-folders -o "$PF" || true
        }
        sudo bash "$PF" -C grey --theme Papirus-Dark || uyar "Papirus klasör rengi değiştirilemedi"
    fi

    # * Capitaine imleci yalnız Arch'ta paket; ötekilerde aynı (mimariden bağımsız) Arch paketinden ev dizinine açılır
    if [[ ! -d /usr/share/icons/capitaine-cursors && ! -d ~/.local/share/icons/capitaine-cursors ]]; then
        mkdir -p ~/.local/share/icons
        {
            curl -fsSL https://archlinux.org/packages/extra/any/capitaine-cursors/download/ -o "$GECICI/imlec.tar.zst" \
                && tar --zstd -xf "$GECICI/imlec.tar.zst" -C ~/.local/share/icons --strip-components=3 usr/share/icons/capitaine-cursors
        } || uyar "capitaine-cursors kurulamadı; imleç KDE varsayılanında kalır"
    fi
}

# ? Canlı oturuma uygula
canli_oturum() {
    if ((CANLI)); then
        systemctl --user start plasma-plasmashell 2> /dev/null || (setsid plasmashell > /dev/null 2>&1 &)
        qdbus6 org.kde.KWin /KWin reconfigure 2> /dev/null || true
        qdbus6 org.kde.kded6 /modules/gtkconfig org.kde.GtkConfig.setGtkTheme Kekik 2> /dev/null || true
    fi
}

kurulum "kekik kde" "tema, yazı tipi, panel, kısayollar" 8
sudo_ac
adim "Paketler" paketler
adim "Kaynak" kaynak
adim "Eski ayarların yedeği" yedek
adim "Ayarlar ve tema" kopya
adim "Yazı tipleri" yazi_tipleri
adim "Kullanıcıya uyarlama" uyarla
adim "Simgeler ve imleç" simgeler
adim "Açık oturuma uygulama" canli_oturum
bitti
[[ -z $YEDEK ]] || bilgi yedek "${YEDEK/#"$HOME"/\~}"
bilgi panel "$EKRAN ekrana kuruldu; sonradan ekran takılırsa betik yeniden koşulur"
bilgi sırada "oturumu kapatıp aç: kısayollar ve imleç o zaman tam geçer"
