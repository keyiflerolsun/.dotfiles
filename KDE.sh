#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Kekik KDE: tema (GTK dahil), panel yerleşimi, kısayollar ve KDE ayarları; dağıtımdan bağımsız (Arch, Debian/Ubuntu, Fedora, openSUSE).
# Gerekenler: KDE Plasma 6, git, rsync. Değişen ayarların eski hâli ev dizinine kde-yedek-*.tar.gz olarak alınır.

# Yüklemek İçin: `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/KDE.sh | bash`

set -euo pipefail

command -v kwriteconfig6 >/dev/null || { echo "KDE Plasma 6 bulunamadı (kwriteconfig6 yok)" >&2; exit 1; }

# ? Paketler: Kvantum, Papirus, Yakuake; Arch'ta imleç, bulanıklık efekti ve klasör rengi de
# * Paket adı dağıtıma göre değişir; eksik paket kurulumu durdurmaz, tema o parçada KDE varsayılanına düşer
if command -v pacman >/dev/null; then
  sudo pacman -S --needed --noconfirm git rsync kvantum papirus-icon-theme capitaine-cursors yakuake appmenu-gtk-module || echo "UYARI: pacman paketleri kurulamadı"
  for aur in paru yay; do
    command -v $aur >/dev/null && { $aur -S --needed --noconfirm kwin-effects-better-blur-dx papirus-folders || echo "UYARI: AUR paketleri kurulamadı"; break; }
  done
elif command -v apt-get >/dev/null; then
  sudo apt-get update -qq && sudo apt-get install -y git rsync qt6-style-kvantum papirus-icon-theme yakuake appmenu-gtk-module-common appmenu-gtk3-module || echo "UYARI: apt paketleri kurulamadı"
elif command -v dnf >/dev/null; then
  sudo dnf install -y git rsync kvantum papirus-icon-theme yakuake || echo "UYARI: dnf paketleri kurulamadı"
elif command -v zypper >/dev/null; then
  sudo zypper -n in git rsync kvantum-qt6 papirus-icon-theme yakuake || echo "UYARI: zypper paketleri kurulamadı"
else
  echo "UYARI: paket yöneticisi tanınmadı; Kvantum, Papirus ve Yakuake elle kurulmalı"
fi

# ? Kaynak: depodan koşulursa yanındaki .dots, `curl | bash` ile koşulursa sığ klon
KAYNAK=$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" && pwd)
if [[ ! -d $KAYNAK/.dots/.local/share/plasma/look-and-feel/Kekik ]]; then
  KAYNAK=$(mktemp -d)
  trap 'rm -rf "$KAYNAK"' EXIT
  git clone -q --depth 1 https://github.com/keyiflerolsun/.dotfiles.git "$KAYNAK"
fi
D=$KAYNAK/.dots

AYAR=(kdedefaults kdeglobals kwinrc kglobalshortcutsrc kcminputrc ksplashrc plasmarc plasmashellrc kscreenlockerrc
      plasma-org.kde.plasma.desktop-appletsrc konsolerc yakuakerc dolphinrc kiorc Kvantum)
VERI=(color-schemes/Kekik.colors aurorae/themes/Kekik plasma/desktoptheme/Kekik plasma/look-and-feel/Kekik plasma/plasmoids
      wallpapers/Kekik konsole yakuake/skins/Kekik icons/hicolor/scalable/apps/kekik.svg)

# ? Yedek: üzerine yazılacak var olan ayarlar
YEDEK=~/kde-yedek-$(date +%Y%m%d-%H%M%S).tar.gz
VAR=()
for f in "${AYAR[@]}"; do [[ -e ~/.config/$f ]] && VAR+=(".config/$f"); done
for v in "${VERI[@]}"; do [[ -e ~/.local/share/$v ]] && VAR+=(".local/share/$v"); done
[[ -e ~/.themes/Kekik ]] && VAR+=(".themes/Kekik")
(( ${#VAR[@]} )) && tar -czf "$YEDEK" -C ~ "${VAR[@]}" && echo "Yedek: $YEDEK"

# ? Panel: plasmashell kapanırken yerleşimi diske yazar; kopyadan önce durur, sonra açılır
CANLI=0
if pgrep -x plasmashell >/dev/null; then
  CANLI=1
  systemctl --user stop plasma-plasmashell 2>/dev/null || kquitapp6 plasmashell 2>/dev/null || true
  while pgrep -x plasmashell >/dev/null; do sleep 0.5; done
fi

# ? Kopya
mkdir -p ~/.config
for f in "${AYAR[@]}"; do rsync -a "$D/.config/$f" ~/.config/; done
for v in "${VERI[@]}"; do
  mkdir -p ~/.local/share/"$(dirname "$v")" && rsync -a "$D/.local/share/$v" ~/.local/share/"$(dirname "$v")"/
done
mkdir -p ~/.themes && rsync -a --delete "$D/.themes/Kekik/" ~/.themes/Kekik/

# * Ayarlardaki ev dizini yolu bu kullanıcınınkiyle değişir; dosyası olmayan duvar kâğıdı Kekik'e düşer
KEKIK="file://$HOME/.local/share/wallpapers/Kekik/"
for f in plasma-org.kde.plasma.desktop-appletsrc kscreenlockerrc plasmarc; do
  sed -i "s#/home/keyiflerolsun#$HOME#g" ~/.config/$f
  awk -v k="$KEKIK" '/^(Preview)?Image=file:\/\//{ i=index($0,"file://"); p=substr($0,i+7)
       if (system("test -e \"" p "\"")) { print substr($0,1,i-1) k; next } } { print }' ~/.config/$f > ~/.config/$f.yeni
  mv ~/.config/$f.yeni ~/.config/$f
done

# * better-blur (yalnız AUR) yoksa KWin'in kendi bulanıklığı açılır; yoksa pencereler bulanıksız kalırdı
if ! compgen -G "/usr/lib*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" >/dev/null \
   && ! compgen -G "/usr/lib/*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" >/dev/null; then
  kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled false
  kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
fi

# * GTK uygulamaları Kekik GTK temasını alır (oturum yoksa da settings.ini'den)
for v in gtk-3.0 gtk-4.0; do mkdir -p ~/.config/$v && kwriteconfig6 --file ~/.config/$v/settings.ini --group Settings --key gtk-theme-name Kekik; done

# * Papirus klasörleri gri (papirus-folders yalnız kuruluysa)
command -v papirus-folders >/dev/null && sudo papirus-folders -C grey --theme Papirus-Dark || true
[[ -d /usr/share/icons/capitaine-cursors ]] || echo "UYARI: capitaine-cursors yok; imleç KDE varsayılanında kalır"

# ? Canlı oturuma uygula
if (( CANLI )); then
  systemctl --user start plasma-plasmashell 2>/dev/null || (setsid plasmashell >/dev/null 2>&1 &)
  qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || true
  qdbus6 org.kde.kded6 /modules/gtkconfig org.kde.GtkConfig.setGtkTheme Kekik 2>/dev/null || true
fi
echo "Kekik KDE kuruldu; kısayollar ve imleç oturumu kapatıp açınca tam geçer."
