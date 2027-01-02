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

FAZLA=''
# depodakiler <ad...>: dağıtımın deposunda olan paketler. apt tek bilinmeyen adda hiçbirini kurmaz (Ubuntu 24.04'te Qt 6 Kvantum'u yok)
depodakiler() {
    local p var='Candidate: [^(]'
    for p in "$@"; do
        if [[ $(LC_ALL=C apt-cache policy "$p") =~ $var ]]; then echo "$p"; else uyar "paket bu dağıtımda yok: $p" >&2; fi
    done
}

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
        apt_ update || uyar "paket listesi yenilenemedi"
        mapfile -t ADLAR < <(depodakiler git rsync curl zstd qt6-style-kvantum papirus-icon-theme yakuake appmenu-gtk-module-common appmenu-gtk3-module \
            fonts-noto-color-emoji)
        apt_ install "${ADLAR[@]}" || uyar "apt paketleri kurulamadı"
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
    krunnerrc ksmserverrc spectaclerc autostart/org.kde.yakuake.desktop)
VERI=(color-schemes/Kekik.colors aurorae/themes/Kekik plasma/desktoptheme/Kekik plasma/look-and-feel/Kekik plasma/plasmoids
    wallpapers/Kekik konsole konsole/Kekik.colorscheme yakuake/skins/Kekik dbus-1/services/org.kde.yakuake.service icons/hicolor/scalable/apps/kekik.svg org.kde.syntax-highlighting/themes/Kekik.theme)

# * Kekik daha önce kurulduysa kullanıcının yerleşimi korunur; PANEL=1 depodaki yerleşimi baştan kurar
YERLESIM=(plasma-org.kde.plasma.desktop-appletsrc plasmashellrc)
# * Kurulu masaüstünde depodaki değeri yazılan anahtarlar yalnız temanındır (renk, simge, imleç, pencere süsü, yazı tipi); ötekinde kullanıcınınki kalır
TEMA='^(\[Color(s:|Effects:).*|\[WM\] .*|\[General\] ColorScheme(Hash)?|\[KDE\] (LookAndFeelPackage|widgetStyle)|\[Icons\] Theme|\[Theme\] name'
TEMA+='|\[Mouse\] cursorTheme|\[KSplash\] Theme|\[Appearance\] (Skin|ColorScheme|Font)|\[org\.kde\.kdecoration2\] (theme|library))$'
if grep -qs '^name=Kekik$' ~/.config/plasmarc; then KURULU=1; else KURULU=0; fi

# birlestir <depodaki> <canlı> <çıktı>: canlı dosyaya eksik anahtarları ekler, tema anahtarlarını yeniler, ötekine dokunmaz; değişeni ve ekleneni basar
birlestir() {
    TEMA=$TEMA awk -v cikti="$3" -v ev="$HOME" -v kul="$(id -un)" '
        function eksikler(g,   i, a) {
            for (i = 1; i <= sayi[g]; i++) {
                a = sira[g, i]
                if (!((g, a) in yazildi)) { print a "=" deger[g, a] > cikti; print g " " a ": eklenir " deger[g, a]; yazildi[g, a] }
            }
        }
        function bosluk() { while (bos > 0) { print "" > cikti; bos-- } }
        BEGIN { printf "" > cikti }
        FNR == 1 { grup = "" }
        NR == FNR {
            if (/^\[/) { grup = $0; if (!(grup in sayi)) { sayi[grup] = 0; gruplar[++n] = grup } }
            else if (e = index($0, "=")) {
                if (!(grup in sayi)) { sayi[grup] = 0; gruplar[++n] = grup }
                a = substr($0, 1, e - 1); d = substr($0, e + 1)
                gsub("/home/keyiflerolsun", ev, d); if (d ~ /^keyiflerolsun(\.profile)?$/) sub("keyiflerolsun", kul, d)
                if (!((grup, a) in deger)) sira[grup, ++sayi[grup]] = a
                deger[grup, a] = d
            }
            next
        }
        /^$/ { bos++; next }
        /^\[/ { eksikler(grup); bosluk(); grup = $0; gorulen[grup]; print > cikti; next }
        { bosluk() }
        (e = index($0, "=")) && ((grup, a = substr($0, 1, e - 1)) in deger) {
            d = substr($0, e + 1); yazildi[grup, a]
            if (d != deger[grup, a] && grup " " a ~ ENVIRON["TEMA"]) { print grup " " a ": " d " → " deger[grup, a]; print a "=" deger[grup, a] > cikti; next }
        }
        { print > cikti }
        END {
            eksikler(grup)
            for (i = 1; i <= n; i++) if (gruplar[i] != grup && !(gruplar[i] in gorulen) && sayi[gruplar[i]]) {
                print "\n" gruplar[i] > cikti; eksikler(gruplar[i])
            }
        }' "$1" "$2"
}

# ayarlar <yaz>: 1 yazar, 0 yalnız ne değişeceğini basar. Kurulu makinede ayar dosyası birleştirilir, yerleşim kalır; ilk kurulumda bütünüyle kopyalanır
ayarlar() {
    local f ad kaynak hedef fark kuru=(-n)
    (($1)) && kuru=()
    for f in "${AYAR[@]/#/.config/}" "${VERI[@]/#/.local/share/}"; do
        [[ $f == */konsole ]] && f+=/keyiflerolsun.profile
        ad=${f##*/} kaynak=$D/$f hedef=$HOME/$f
        [[ $ad == keyiflerolsun.profile ]] && hedef=${hedef%/*}/$(id -un).profile
        if ((KURULU)) && [[ -f $hedef && " ${YERLESIM[*]} " == *" $ad "* ]]; then
            ((${PANEL:-0})) || continue
        elif ((KURULU)) && [[ -f $hedef && $ad =~ (rc|globals|\.profile)$ ]]; then
            fark=$(birlestir "$kaynak" "$hedef" "$GECICI/birlesen")
            [[ -n $fark ]] || continue
            sed "s#^#$ad #" <<< "$fark"
            # * Üzerine yazılır, taşınmaz: dosyanın izni ve bağlantısı kalır
            ((! $1)) || cat "$GECICI/birlesen" > "$hedef"

            continue
        fi
        (($1)) && mkdir -p "${hedef%/*}"
        [[ -d $kaynak ]] && kaynak+=/ hedef+=/
        # Hedef klasör yokken rsync kuru koşuda düşer; gerçek koşuda yukarıda açılır
        if ((! $1)) && [[ ! -d ${hedef%/*} ]]; then
            echo "${f#.*/} eklenir"; continue
        fi
        rsync -a "${kuru[@]}" --checksum --out-format="${f#.*/} %n yenilenir" "$kaynak" "$hedef" | grep -v '/ yenilenir$' || true
    done
}

# ? Yedek: üzerine yazılacak var olan ayarlar
yedek() {
    YEDEK=~/kde-yedek-$(date +%Y%m%d-%H%M%S).tar.gz
    VAR=()
    for f in "${AYAR[@]}"; do [[ -e ~/.config/$f ]] && VAR+=(".config/$f"); done
    for v in "${VERI[@]}"; do [[ -e ~/.local/share/$v ]] && VAR+=(".local/share/$v"); done
    for v in .themes/Kekik .fonts; do [[ -e ~/$v ]] && VAR+=("$v"); done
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

# ? Bu makinede kurulu olmayan öğe (ör. hava durumu, KDE Connect) depodaki yerleşimden çıkar: panelde boş kutu bırakırdı.
# Görev çubuğu bulunamıyorsa eklentiler başka yerdedir, hiçbir şey çıkarılmaz
olmayan_ogeler() {
    local ad yerlesim=~/.config/plasma-org.kde.plasma.desktop-appletsrc kurulu
    kurulu=$(ls ~/.local/share/plasma/plasmoids /usr/share/plasma/plasmoids /usr/lib*/qt6/plugins/plasma/applets \
        /usr/lib/*/qt6/plugins/plasma/applets 2> /dev/null | sed 's/\.so$//' | sort -u) || true
    grep -qx org.kde.plasma.icontasks <<< "$kurulu" || return 0
    awk -v kurulu="$kurulu" '
        BEGIN { n = split(kurulu, s, "\n"); for (i = 1; i <= n; i++) var[s[i]] }
        /^\[/ { grup = $0 }
        NR == FNR { if (grup ~ /\[Applets\]\[[0-9]+\]$/ && sub(/^plugin=/, "") && !($0 in var)) sil[grup]; next }
        /^\[/ { atla = 0; for (g in sil) if (index($0, g) == 1) atla = 1 }
        !atla' "$yerlesim" "$yerlesim" > "$GECICI/ogeler"
    cat "$GECICI/ogeler" > "$yerlesim"
}

# ? Plasma'nın o an gösterdiği paneller: "<no> <ekran>" satırları; kapalıysa boş
gorunen_paneller() {
    busctl --user --json=short call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s \
        'panels().forEach(p => print(p.id + " " + p.screen + "\n"))' 2> /dev/null | grep -oE '[0-9]+ -?[0-9]+' || true
}

# ? Kurulu yerleşimin onarımı: depodan gelen iki panel aynı ekranın aynı kenarındaysa (masaüstünde aynı ekran ve etkinlik) biri kalır, fazlası silinir.
# Takılı olmayan ekranın paneli kendi ekran numarasını taşır, çakışma sayılmaz; kullanıcının eklediği panele ve öğeye dokunulmaz
# fazla_parcalar <görünen paneller>: silinecek parçaların numaraları
fazla_parcalar() {
    local yerlesim=~/.config/plasma-org.kde.plasma.desktop-appletsrc
    [[ -f $yerlesim ]] || return 0
    awk -v canli="$1" '
        BEGIN { n = split(canli, s, "\n"); for (i = 1; i <= n; i++) { split(s[i], p, " "); if (p[2] >= 0 && p[2] != "") ekran[p[1]] = p[2] } }
        /^\[/ { id = ""; if ($0 ~ /^\[Containments\]\[[0-9]+\]$/) { split($0, a, /[][]+/); id = a[3] } }
        id != "" && (e = index($0, "=")) { d[FILENAME == ARGV[1], id, substr($0, 1, e - 1)] = substr($0, e + 1); if (FILENAME == ARGV[1]) sira[id]; else var[id] }
        END {
            for (id in sira) {
                if (!(id in var) || d[1, id, "plugin"] != d[0, id, "plugin"] || d[1, id, "location"] != d[0, id, "location"]) continue
                yer = (id in ekran ? ekran[id] : d[0, id, "lastScreen"]) "|" d[0, id, "location"] "|" d[0, id, "activityId"]
                if (!(yer in kalan)) { kalan[yer] = id; continue }
                # Birinci ekranın parçası kalır: üç ekranlı düzende en dolu olan odur
                eski = kalan[yer]
                if (d[1, id, "lastScreen"] < d[1, eski, "lastScreen"]) { print eski; kalan[yer] = id } else print id
            }
        }' "$D/.config/${yerlesim##*/}" "$yerlesim"
}

# yerlesim_onar <numaralar>
yerlesim_onar() {
    local f
    for f in ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/.config/plasmashellrc; do
        [[ -n $1 && -f $f ]] || continue
        awk -v fazla="$1" '
            BEGIN { n = split(fazla, s, "\n"); for (i = 1; i <= n; i++) sil[s[i]] }
            /^\[/ { split($0, a, /[][]+/); no = a[3]; sub(/^Panel /, "", no); atla = (a[2] == "Containments" || a[2] == "PlasmaViews") && no in sil }
            !atla' "$f" > "$GECICI/onarilan"
        cat "$GECICI/onarilan" > "$f"
    done
}

# ? Panel: plasmashell kapanırken yerleşimi diske yazar; kopyadan önce durur, sonra açılır
kopya() {
    EKRAN=$(ekran_sayisi)
    PANELLER=$(gorunen_paneller)
    CANLI=0
    if pgrep -x plasmashell > /dev/null; then
        CANLI=1
        systemctl --user stop plasma-plasmashell 2> /dev/null || kquitapp6 plasmashell 2> /dev/null || true
        while pgrep -x plasmashell > /dev/null; do sleep 0.5; done
    fi

    mkdir -p ~/.config
    ayarlar 1
    mkdir -p ~/.themes && rsync -a --delete "$D/.themes/Kekik/" ~/.themes/Kekik/
    if ((KURULU && ! ${PANEL:-0})); then
        FAZLA=$(fazla_parcalar "$PANELLER")
        yerlesim_onar "$FAZLA"
    else
        ekranlara_uyarla "$EKRAN"
        olmayan_ogeler
    fi
}

# ? Eski sürümler yazı tiplerini ~/.fonts'a yazıyordu. Oradaki JetBrains Mono'nun simgeleri bugünkünden eksiktir ve aynı adla öne geçebilir.
# Klasörü betik yazdıysa (GE_Inspira ile zekton birlikte yalnız bu depoda var) bilinen adlar silinir, kullanıcının eklediği kalır
eski_yazi_tipleri() {
    local f
    [[ -f ~/.fonts/GE_Inspira.ttf && -f ~/.fonts/"zekton rg.ttf" ]] || return 0
    for f in ~/.fonts/"JetBrains Mono "*"Nerd Font Complete"*.ttf ~/.fonts/NotoColorEmoji.ttf; do rm -f "$f"; done
    for f in "$D"/.local/share/fonts/*; do rm -f ~/.fonts/"${f##*/}"; done
    rmdir ~/.fonts 2> /dev/null || true
}

# ? Yazı tipleri: Konsole'un JetBrainsMono Nerd Font'u; sistem paketi varsa depodaki kopya atlanır
yazi_tipleri() {
    local haric=()
    if [[ -f /usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf ]]; then
        haric=(--exclude='JetBrainsMonoNerdFont*')
    fi
    mkdir -p ~/.local/share/fonts && rsync -a "${haric[@]}" "$D/.local/share/fonts/" ~/.local/share/fonts/
    eski_yazi_tipleri
    fc-cache -f || uyar "yazı tipi önbelleği yenilenemedi (fc-cache)"
}

# ? Kopyalanan ayarları bu kullanıcıya ve makineye uyarla
uyarla() {
    # * Depodaki kullanıcı adı oturumunkiyle değişir: panel başlığının pencere yokken gösterdiği ad ve Konsole profili
    KUL=$(id -un)
    PROFIL=~/.local/share/konsole/$KUL.profile
    if [[ $KUL != keyiflerolsun ]]; then
        sed -i "s#^Name=keyiflerolsun\$#Name=$KUL#" "$PROFIL"
        sed -i "s#^DefaultProfile=keyiflerolsun\.profile\$#DefaultProfile=$KUL.profile#" ~/.config/konsolerc
        sed -i "s#^altTxt=keyiflerolsun\$#altTxt=$KUL#" ~/.config/plasma-org.kde.plasma.desktop-appletsrc
    fi

    # * Konsole profili zsh açar; zsh ya da .zshrc yoksa kullanıcının kendi kabuğu yazılır (ayarsız zsh kurulum sihirbazına düşer)
    if [[ ! -x /bin/zsh || ! -f ~/.zshrc ]]; then
        KABUK=$(getent passwd "$KUL" | cut -d: -f7)
        sed -i "s#^Command=/bin/zsh\$#Command=${KABUK:-/bin/bash}#" "$PROFIL"
    fi

    # * Korunan yerleşim kullanıcınındır: resmi o an bulunmasa da (bağlı olmayan disk) seçimi kalır
    if ((! KURULU || ${PANEL:-0})); then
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
    fi

    # * better-blur (yalnız AUR) yoksa KWin'in kendi bulanıklığı açılır; yoksa pencereler bulanıksız kalırdı
    if ! compgen -G "/usr/lib*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" > /dev/null \
        && ! compgen -G "/usr/lib/*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" > /dev/null; then
        kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled false
        kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
    fi

    # * Kvantum'un Qt 6 eklentisi yoksa pencere stili Breeze olur; renkler yine Kekik'tir
    if ! compgen -G "/usr/lib*/qt6/plugins/styles/libkvantum.so" > /dev/null && ! compgen -G "/usr/lib/*/qt6/plugins/styles/libkvantum.so" > /dev/null; then
        kwriteconfig6 --file kdedefaults/kdeglobals --group KDE --key widgetStyle Breeze
    fi

    # * GTK uygulamaları Kekik GTK temasını alır (oturum yoksa da settings.ini'den)
    for v in gtk-3.0 gtk-4.0; do mkdir -p ~/.config/$v && kwriteconfig6 --file ~/.config/$v/settings.ini --group Settings --key gtk-theme-name Kekik; done
}

# ? Konsole'un araç çubukları gizli gelir. Görünürlük ayar dosyasında değil pencere durumunda durur (Qt'nin kaydı): kullanıcının
# kaydı varsa dokunulmaz, açtığı çubuk kapanmaz
konsole_cubugu() {
    local durum=(--file "$HOME/.local/state/konsolestaterc" --group MainWindow --key State)
    [[ -z $(kreadconfig6 "${durum[@]}") ]] || return 0
    mkdir -p ~/.local/state
    kwriteconfig6 "${durum[@]}" "AAAA/wAAAAD9AAAAAQAAAAAAAAAAAAAAAPwCAAAAAvsAAAAiAFEAdQBpAGMAawBDAG8AbQBtAGEAbgBkAHMARABvAGMAawAAAAAA/////wAAAUoA////+wAAABwAUwBTAEgATQBhAG4AYQBnAGUAcgBEAG8AYwBrAAAAAAD/////AAAA5AD///8AAAeAAAADwgAAAAQAAAAEAAAACAAAAAj8AAAAAQAAAAIAAAACAAAAFgBtAGEAaQBuAFQAbwBvAGwAQgBhAHIAAAAAAP////8AAAAAAAAAAAAAABwAcwBlAHMAcwBpAG8AbgBUAG8AbwBsAGIAYQByAAAAAAD/////AAAAAAAAAAA="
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

# ? Giriş ekranı (Plasma Login Manager): duvar kâğıdı seçilmemişse Kekik. Renk, imleç ve yazı tipini KDE'nin kendi düğmesi eşitler (sonda
# yazılır); betikten çağrılacak komutu yok. Başka giriş yöneticisine dokunulmaz
giris_ekrani() {
    local resim=(--file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image)
    GIRIS=0
    if [[ $(readlink -f /etc/systemd/system/display-manager.service) != */plasmalogin.service ]]; then
        echo "giriş yöneticisi plasmalogin değil, atlandı"
        return
    fi

    # * Giriş ekranı ev dizinini okuyamaz: Plasma teması, yazı tipleri ve duvar kâğıdı sisteme de kurulur
    # * -L: temanın renk dosyası (colors) bağdır, kopyası yazılır; atlansa giriş ekranı renksiz kalırdı
    GIRIS=1
    sudo mkdir -p /usr/local/share/fonts/kekik
    sudo rsync -rtL --chmod=D755,F644 "$D/.local/share/plasma/desktoptheme/Kekik" /usr/share/plasma/desktoptheme/
    sudo rsync -rtL --chmod=D755,F644 "$D/.local/share/wallpapers/Kekik" /usr/share/wallpapers/
    sudo rsync -rtL --chmod=D755,F644 "$D/.local/share/fonts/" /usr/local/share/fonts/kekik/
    [[ -z $(kreadconfig6 "${resim[@]}") ]] || return 0
    sudo kwriteconfig6 "${resim[@]}" file:///usr/share/wallpapers/Kekik/
}

# ? Canlı oturuma uygula
canli_oturum() {
    if ((CANLI)); then
        systemctl --user start plasma-plasmashell 2> /dev/null || (setsid plasmashell > /dev/null 2>&1 &)
        qdbus6 org.kde.KWin /KWin reconfigure 2> /dev/null || true
        qdbus6 org.kde.kded6 /modules/gtkconfig org.kde.GtkConfig.setGtkTheme Kekik 2> /dev/null || true
    fi
}

# ? `KDE.sh -n`: hiçbir şey yazmaz, değişecek ayarları listeler
if [[ ${1:-} == -n ]]; then
    kaynak
    baslik "kekik kde" "yalnız fark"
    if ((KURULU)); then
        fark=$(ayarlar 0)
        FAZLA=$(fazla_parcalar "$(gorunen_paneller)")
        [[ -z $FAZLA ]] || fark+="${fark:+$'\n'}üst üste binen $(wc -l <<< "$FAZLA") panel ve masaüstü silinir"
        if [[ -n $fark ]]; then sed 's/^/    /' <<< "$fark"; else iyi ayarlar "değişecek ayar yok"; fi
    else
        bilgi "ilk kurulum" "ayar dosyalarının hepsi depodakiyle değişir, eskileri yedeklenir"
    fi
    temizlik

    exit 0
fi

kurulum "kekik kde" "tema, yazı tipi, panel, kısayollar" 10
sudo_ac
adim "Paketler" paketler
adim "Kaynak" kaynak
((KURULU)) && ayarlar 0 | sed 's/^/      /'
adim "Eski ayarların yedeği" yedek
adim "Ayarlar ve tema" kopya
adim "Yazı tipleri" yazi_tipleri
adim "Kullanıcıya uyarlama" uyarla
adim "Konsole araç çubuğu" konsole_cubugu
adim "Simgeler ve imleç" simgeler
adim "Giriş ekranı" giris_ekrani
adim "Açık oturuma uygulama" canli_oturum
bitti
[[ -z $YEDEK ]] || bilgi yedek "${YEDEK/#"$HOME"/\~}"
if [[ -n $FAZLA ]]; then
    bilgi panel "üst üste binen $(wc -l <<< "$FAZLA") panel ve masaüstü silindi, yerleşimin kalanı korundu; eski hâli yedekte"
elif ((KURULU && ! ${PANEL:-0})); then
    bilgi panel "yerleşimin korundu; depodakini baştan kurmak için: PANEL=1 make kde"
else
    bilgi panel "$EKRAN ekrana kuruldu; sonradan ekran takılırsa: PANEL=1 make kde"
fi
((GIRIS)) && bilgi "giriş ekranı" "kcmshell6 kcm_plasmalogin: Plasma ayarlarını uygula (renk, imleç, yazı tipi)"
bilgi sırada "oturumu kapatıp aç: kısayollar ve imleç o zaman tam geçer"
