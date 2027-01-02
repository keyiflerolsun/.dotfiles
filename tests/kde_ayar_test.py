#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""KDE.sh ayar yazımı denetimi: python3 tests/kde_ayar_test.py (depo kökünden; geçici ev dizininde koşar, masaüstüne dokunmaz)."""

from pathlib import Path
import re, shutil, subprocess, tempfile, unittest

KOK      = Path(__file__).resolve().parent.parent
YERLESIM = "plasma-org.kde.plasma.desktop-appletsrc"
KOMUT    = """set -euo pipefail
GECICI=$(mktemp -d); trap 'rm -rf "$GECICI"' EXIT
D=$1/.dots
eval "$(sed -n '/^AYAR=(/,/^# ? Yedek/p' "$1/KDE.sh")"
ayarlar "$2"
"""
ONAR     = """set -euo pipefail
GECICI=$(mktemp -d); trap 'rm -rf "$GECICI"' EXIT
D=$1/.dots
eval "$(sed -n '/^fazla_parcalar() {/,/^}/p; /^yerlesim_onar() {/,/^}/p' "$1/KDE.sh")"
FAZLA=$(fazla_parcalar "$2"); yerlesim_onar "$FAZLA"; printf %s "$FAZLA"
"""

OGELER   = """set -euo pipefail
GECICI=$(mktemp -d); trap 'rm -rf "$GECICI"' EXIT
eval "$(sed -n '/^olmayan_ogeler() {/,/^}/p' "$1/KDE.sh")"
ls() { printf '%s\\n' $2; return 2; }
olmayan_ogeler
"""
YAZI     = """set -euo pipefail
D=$1/.dots
eval "$(sed -n '/^eski_yazi_tipleri() {/,/^}/p' "$1/KDE.sh")"
eski_yazi_tipleri
"""


@unittest.skipUnless(shutil.which("rsync"), "rsync yok")
class KdeAyar(unittest.TestCase):
    def setUp(self):
        gecici = tempfile.TemporaryDirectory()
        self.addCleanup(gecici.cleanup)
        self.ev    = Path(gecici.name)
        self.depo  = KOK / ".dots/.config"
        self.canli = self.ev / ".config"

    def kos(self, yaz, komut=KOMUT, **ortam):
        sonuc = subprocess.run(
            ["bash", "-c", komut, "kde", str(KOK), str(yaz)],
            env            = {"PATH" : "/usr/bin:/bin", "HOME" : str(self.ev), "LC_ALL" : "C.UTF-8", **ortam},
            capture_output = True,
            text           = True
        )
        self.assertEqual(sonuc.returncode, 0, sonuc.stderr)

        return sonuc.stdout

    def hal(self):
        return {str(y.relative_to(self.ev)) : y.read_bytes() for y in self.ev.rglob("*") if y.is_file()}

    def kullan(self):
        "Kurulu masaüstünde kullanıcının değiştirdikleri: değer, kısayol, yeni anahtar, yeni grup, yerleşim."
        self.kos(1)
        kisayol = self.canli / "kglobalshortcutsrc"
        metin   = kisayol.read_text()
        satir   = next(s for s in metin.splitlines() if "=Meta+" in s)
        kisayol.write_text(metin.replace(satir, satir.replace("=Meta+", "=Ctrl+Alt+", 1)))
        for ad, eski, yeni in (
            ("yakuakerc", "Height=48", "Height=100"), ("dolphinrc", "ShowStatusBar=FullWidth", "ShowStatusBar=Small"), (
                "spectaclerc",
                "rememberSelectionRect=Never",
                "rememberSelectionRect=Always"
            ),
            ("plasmarc", "[Wallpapers]", "[Wallpapers]\nusersWallpapers=/a.png"),
            ("kwinrc", "", "[Kendi]\nanahtar=1\n\n")
        ):
            dosya = self.canli / ad
            metin = dosya.read_text()
            self.assertIn(eski, metin)
            dosya.write_text(metin.replace(eski, yeni, 1))

        (self.canli / YERLESIM).write_text("[Containments][9]\nImage=file:///a.png\n")

    def test_ilk_kurulum_depodakini_kopyalar(self):
        self.kos(1)
        for ad in ("kwinrc", "kglobalshortcutsrc", YERLESIM, "plasmashellrc", "yakuakerc"):
            self.assertEqual((self.canli / ad).read_bytes(), (self.depo / ad).read_bytes(), ad)

    def test_kurulu_masaustunde_kullanicinin_ayari_kalir(self):
        self.kullan()
        once = self.hal()
        self.assertEqual(self.kos(1), "")
        self.assertEqual(self.hal(), once)

    def test_tema_yenilenir_eksik_eklenir(self):
        self.kullan()
        dosya = self.canli / "kdeglobals"
        dosya.write_text(dosya.read_text().replace("ColorScheme=Kekik", "ColorScheme=Baska", 1).replace("contrast=4", "contrast=7", 1))
        (self.canli / "ksmserverrc").write_text("[General]\nkendi=1\n")
        once  = self.hal()
        cikti = self.kos(0)
        self.assertEqual(self.hal(), once)
        self.assertEqual(self.kos(1), cikti)
        self.assertEqual(cikti.splitlines(), ["kdeglobals [General] ColorScheme: Baska → Kekik", "ksmserverrc [General] loginMode: eklenir emptySession"])
        self.assertIn("contrast=7", dosya.read_text())
        self.assertEqual((self.canli / "ksmserverrc").read_text(), "[General]\nkendi=1\nloginMode=emptySession\n")
        self.assertEqual(self.kos(1), "")

    def test_olmayan_klasor_kuru_kosuda_listelenir(self):
        self.kos(1)
        shutil.rmtree(self.ev / ".local/share/org.kde.syntax-highlighting")
        self.assertEqual(self.kos(0), "share/org.kde.syntax-highlighting/themes/Kekik.theme eklenir\n")
        self.kos(1)
        self.assertEqual(self.kos(0), "")

    def test_panel_istenirse_yerlesim_bastan_kurulur(self):
        self.kullan()
        self.kos(1, PANEL="1")
        self.assertEqual((self.canli / YERLESIM).read_bytes(), (self.depo / YERLESIM).read_bytes())
        self.assertIn("Height=100", (self.canli / "yakuakerc").read_text())

    def parcalar(self):
        "Yerleşimdeki panel ve masaüstlerinin numaraları, plasmashellrc'deki panellerle."
        kaplar  = re.findall(r"^\[Containments\]\[(\d+)\]$", (self.canli / YERLESIM).read_text(), re.M)
        paneler = re.findall(r"^\[PlasmaViews\]\[Panel (\d+)\]$", (self.canli / "plasmashellrc").read_text(), re.M)

        return set(kaplar), set(paneler)

    def test_ust_uste_binen_paneller_onarilir(self):
        "Üç ekranlı yerleşim tek ekrana yığılmışsa depodan gelen fazlası silinir; kullanıcının paneli ve öğesi kalır, ikinci koşu bir şey yapmaz."
        self.kos(1)
        yerlesim = self.canli / YERLESIM
        kendi    = "\n[Containments][300]\nlastScreen=0\nlocation=3\nplugin=org.kde.panel\n\n[Containments][98][Applets][301]\nplugin=org.kde.plasma.notes\n"
        ham      = yerlesim.read_text() + kendi
        yigin    = re.sub(r"^lastScreen=\d+$", "lastScreen=0", ham, flags=re.M)
        canli    = "\n".join(f"{no} 0" for no in (98, 121, 137, 166, 210, 216))
        for metin, gorunen in ((yigin, ""), (ham, canli)):
            with self.subTest(gorunen=gorunen):
                self.kos(1, PANEL="1")
                yerlesim.write_text(metin)
                fazla = {"137", "166", "210", "216"} | ({"208", "209"} if not gorunen else set())
                self.assertEqual(set(self.kos(gorunen, ONAR).split()), fazla)
                kaplar, paneller = self.parcalar()
                self.assertEqual((fazla & kaplar, paneller), (set(), {"98", "121"}))
                self.assertLessEqual({"98", "121", "207", "300"}, kaplar)
                self.assertIn("plugin=org.kde.plasma.notes", yerlesim.read_text())
                once = self.hal()
                self.assertEqual(self.kos(gorunen, ONAR), "")
                self.assertEqual(self.hal(), once)

    def test_kurulu_olmayan_oge_yerlesimden_cikar(self):
        "Eklentisi olmayan öğe bütün gruplarıyla gider, öteki satırlar aynı kalır; eklenti klasörü bulunamazsa hiçbir şey çıkmaz."
        self.kos(1)
        yerlesim = self.canli / YERLESIM
        once     = yerlesim.read_text()
        adlar    = set(re.findall(r"^plugin=(.+)$", once, re.M))
        self.kos(0, OGELER.replace("$2;", "baska;"))
        self.assertEqual(yerlesim.read_text(), once)
        self.kos(0, OGELER.replace("$2;", " ".join(sorted(adlar - {"org.kde.plasma.weather", "org.kde.windowtitle"})) + ";"))
        sonra = yerlesim.read_text()
        self.assertEqual(adlar - set(re.findall(r"^plugin=(.+)$", sonra, re.M)), {"org.kde.plasma.weather", "org.kde.windowtitle"})
        self.assertNotIn("lengthKind=", sonra)
        self.assertLessEqual(set(sonra.splitlines()), set(once.splitlines()))
        self.assertEqual(len(re.findall(r"^plugin=org\.kde\.panel$", sonra, re.M)), 6)

    def test_eski_yazi_tipleri_silinir_kullanicininki_kalir(self):
        klasor = self.ev / ".fonts"
        klasor.mkdir()
        eski = ["JetBrains Mono Regular Nerd Font Complete Mono.ttf", "NotoColorEmoji.ttf", "GE_Inspira.ttf", "zekton rg.ttf"]
        for silinen, kalan in ((eski[:2], eski[:2]), (eski, [])):
            for ad in (*silinen, "Benim Yazım.ttf"):
                (klasor / ad).write_text("x")

            self.kos(0, YAZI)
            self.assertEqual({y.name for y in klasor.iterdir()}, {*kalan, "Benim Yazım.ttf"})

    def test_uc_ekranin_panelleri_ayni(self):
        "Öğeler numarasıyla değil adıyla karşılaştırılır; pencere boyu ve açık kalan sekme kaydı sayılmaz."
        gruplar, grup = {}, ()
        for satir in (self.depo / YERLESIM).read_text().splitlines():
            if satir.startswith("["):
                grup = tuple(re.findall(r"\[([^]]*)\]", satir))
                gruplar.setdefault(grup, {})
            elif "=" in satir:
                ad, deger = satir.split("=", 1)
                gruplar[grup][ad] = deger

        def panel(no):
            ayar = []
            for yol, degerler in gruplar.items():
                if yol[:2] != ("Containments", no) or "ConfigDialog" in yol:
                    continue

                adli = [gruplar.get(yol[:i + 1], {}).get("plugin", "") if i % 2 and yol[i - 1] == "Applets" else ad for i, ad in enumerate(yol)][2:]
                for ad, deger in degerler.items():
                    if ad == "AppletOrder":
                        deger = [gruplar[(*yol[:2], "Applets", oge)]["plugin"] for oge in deger.split(";")]

                    if ad not in ("lastScreen", "currentDetailsTab", "migrated") and not ad.startswith("popup"):
                        ayar.append((adli, ad, deger))

            return sorted(map(str, ayar))

        for ilk, *oteki in (("98", "137", "166"), ("121", "210", "216")):
            for no in oteki:
                with self.subTest(ilk=ilk, no=no):
                    self.assertEqual(panel(no), panel(ilk))

    def test_takili_olmayan_ekranin_paneli_kalir(self):
        "Plasma takılı olmayan ekranın panelini -1 ya da kendi numarasıyla sayar; yerleşim değişmez."
        self.kos(1)
        once = self.hal()
        for gorunen in ("", "98 0\n121 0\n137 -1\n166 -1\n210 -1\n216 -1", "98 0\n121 0\n137 1\n166 2\n210 1\n216 2"):
            with self.subTest(gorunen=gorunen):
                self.assertEqual(self.kos(gorunen, ONAR), "")
                self.assertEqual(self.hal(), once)

if __name__ == "__main__":
    unittest.main()
