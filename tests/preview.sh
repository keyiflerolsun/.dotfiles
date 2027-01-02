#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# README ve tema önizlemesi: depodaki ayarla açılan sanal Plasma'da, uydurma dosya ve adlarla çekilir. Açık masaüstüne dokunmaz:
# ayrı ev dizini, ayrı oturum veriyolu, ekransız kwin.
#   tests/preview.sh           geçici dizine yazar, yolunu basar
#   tests/preview.sh yaz       depodaki fullscreenpreview.jpg ve preview.png'yi yeniler
# Gerekenler: Plasma 6, Konsole, Dolphin, kdialog, spectacle, ImageMagick, uv; better-blur yoksa KWin'in kendi bulanıklığı çizilir.
set -euo pipefail
DEPO=$(cd "$(dirname "$0")/.." && pwd)
HEDEF=$DEPO/.dots/.local/share/plasma/look-and-feel/Kekik/contents/previews
CIKTI=$(mktemp -d "${TMPDIR:-/tmp}/kekik-onizleme.XXXXXX")
# Yol adres çubuğunda ve istemde görünmesin: her şey sahte evin içinde
EV=$CIKTI/ev RT=$CIKTI/rt
trap 'rm -rf "$EV" "$RT"' EXIT
mkdir -p "$EV" && mkdir -m 700 "$RT"
cp -r "$DEPO"/.dots/{.config,.local,.themes} "$EV/"
rm -f "$EV"/.config/autostart/*
grep -rlIZ "/home/keyiflerolsun" "$EV/.config" | xargs -0r sed -i "s#/home/keyiflerolsun#$EV#g"

# Konsole'un araç çubuğu kurulumdaki gibi gizli
HOME=$EV bash -c "$(sed -n '/^konsole_cubugu() {/,/^}/p' "$DEPO/KDE.sh"); konsole_cubugu"

# ? Örnek dosyalar: Dolphin'in klasörü ve istemin git deposu
mkdir -p "$EV"/Örnek/{belgeler,projeler,resimler} "$EV/proje"
cd "$EV/Örnek"
dosya() { head -c "$1" /dev/zero > "$2"; }
dosya 4400000 arsiv.zip
magick -size 320x180 gradient:'#78aae6-#242424' kapak.png
dosya 1000 notlar.txt
dosya 3000 okubeni.md
dosya 12000 rapor.py
dosya 96000 tablo.ods
dosya 2000 kur.sh
chmod +x kur.sh
cd "$EV/proje"
git() { command git -c user.name=kekik -c user.email=kekik@ornek -c commit.gpgsign=false "$@"; }
git init -q -b main
echo 1 | tee uygulama.py sunucu.py okubeni.md > /dev/null
git add . && git commit -qm ilk
echo 2 >> uygulama.py && git add uygulama.py && echo 2 >> sunucu.py

# İstem depodaki dosyadan çizilir; yalnız kullanıcı ve makine adı uydurmadır
sed "s/%n/kekik/g; s/%m/bilgisayar/g" "$DEPO/.dots/.config/zsh/kekik.zsh" > "$EV/istem.zsh"
cat > "$EV/terminal.zsh" << 'Z'
source ~/istem.zsh
# komut <önceki çıkış kodu> <önceki süre, sn> <yazılan komut> [-n: imleç istemin yanında kalır]
komut() { _kekik_an=$(( SECONDS - $2 )); (exit $1); _kekik_ciz; print $4 -P "$_kekik_istem"$'\e[0m'"${3//\%/%%}"; }
k=$'\e[1m' z=$'\e[0m' yesil=$'\e[38;2;80;250;123m' sari=$'\e[38;2;241;250;140m' kirmizi=$'\e[38;2;255;85;85m' soluk=$'\e[38;2;143;143;143m'
clear
cd ~/proje
komut 0 0 "git status -s"
git -c color.ui=always status -s
komut 0 0 "make test"
print "${kirmizi}"$'\uf00d'" 1 test düştü${z}   ${yesil}"$'\uf00c'" 41 geçti${z}   ${soluk}0,8 sn${z}"
komut 2 0 "make build"
print "${k}Derleme bitti:${z} 214 dosya, ${k}38 MB${z}   ${sari}"$'\uf071'" 1 uyarı${z}"
komut 0 75 "cd ~/Örnek && ls"
cd ~/Örnek
ls --color=always -C -w 78
print
komut 0 0 "" -n
sleep 120
Z

# ? Pencerelerin yeri; ilk ekran çekilir
cat > "$EV/yerlestir.js" << 'J'
const yer = {konsole: [40, 82, 760, 430], dolphin: [824, 82, 736, 506], kdialog: [872, 612, 430, 140]};
workspace.windowList().forEach(w => {
    for (const ad in yer) {
        if (String(w.resourceClass).includes(ad)) {
            const [x, y, width, height] = yer[ad];
            w.frameGeometry = {x, y, width, height};
        }
    }
});
workspace.windowList().filter(w => String(w.resourceClass).includes("dolphin")).forEach(w => workspace.activeWindow = w);
J

cat > "$EV/sahne.sh" << 'I'
plasmashell --no-respawn &
js() { busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$1"; }
for _ in $(seq 60); do js 'print(panels().length)' > /dev/null 2>&1 && break; sleep 0.5; done
sleep 6
konsole --separate --hide-menubar --hide-tabbar -e zsh -f ~/terminal.zsh &
dolphin --new-window ~/Örnek &
dolphin_no=$!
kdialog --title "Dosya yöneticisi" --yesno "okubeni.md değişti. Kaydedilsin mi?" --yes-label Kaydet --no-label Vazgeç &
sleep 6
# İlk açılışta gelen yan bölmeler kapanır: terminal bölmesi gerçek makine adını yazar
for eylem in show_terminal_panel show_information_panel show_folders_panel show_places_panel details; do
    qdbus6 "org.kde.dolphin-$dolphin_no" /dolphin/Dolphin_1 org.kde.KMainWindow.activateAction "$eylem"
done
no=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript ~/yerlestir.js yerlestir)
qdbus6 org.kde.KWin "/Scripting/Script$no" org.kde.kwin.Script.run
sleep 4
spectacle -b -n -f -o "$1"
for _ in $(seq 40); do [[ -s $1 ]] && break; sleep 0.5; done
kquitapp6 plasmashell
I

# Yerleşim üç ekranlı: tek ekranda paneller üst üste biner
env -i PATH=/usr/bin:/bin HOME="$EV" USER=kekik LANG=tr_TR.UTF-8 XDG_RUNTIME_DIR="$RT" XDG_CONFIG_DIRS="$EV/.config/kdedefaults:/etc/xdg" \
    XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 \
    QT_QPA_PLATFORM=wayland timeout 120 dbus-run-session -- kwin_wayland --virtual --width 1600 --height 900 --output-count 3 \
    --no-lockscreen --exit-with-session "bash $EV/sahne.sh $CIKTI/ekran.png" > "$CIKTI/gunluk.txt" 2>&1 || true
[[ -s $CIKTI/ekran.png ]] || {
    echo "kare çekilemedi: $CIKTI/gunluk.txt" >&2; exit 1
}

magick "$CIKTI/ekran.png" -crop 1600x900+0+0 +repage -strip -interlace Plane -sampling-factor 4:4:4 -quality 90 "$CIKTI/fullscreenpreview.jpg"
magick "$CIKTI/ekran.png" -crop 1600x900+0+0 +repage -resize 512x288 -strip PNG24:"$CIKTI/preview.png"
uv run -q --no-project -p 3.13 --with pyoxipng python -c \
    'import oxipng, sys; oxipng.optimize(sys.argv[1], level=6, strip=oxipng.StripChunks.safe())' "$CIKTI/preview.png"
if [[ ${1:-} == yaz ]]; then
    cp "$CIKTI"/fullscreenpreview.jpg "$CIKTI"/preview.png "$HEDEF/"
    rm -rf "$CIKTI"
    echo "$HEDEF"
else
    echo "$CIKTI"
fi
