#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""KDE.sh ayar yazımı denetimi: python3 tests/kde_ayar_test.py (depo kökünden; geçici ev dizininde koşar, masaüstüne dokunmaz)."""

from pathlib import Path
import shutil, subprocess, tempfile, unittest

KOK      = Path(__file__).resolve().parent.parent
YERLESIM = "plasma-org.kde.plasma.desktop-appletsrc"
KOMUT    = """set -euo pipefail
GECICI=$(mktemp -d); trap 'rm -rf "$GECICI"' EXIT
D=$1/.dots
eval "$(sed -n '/^AYAR=(/,/^# ? Yedek/p' "$1/KDE.sh")"
ayarlar "$2"
"""


@unittest.skipUnless(shutil.which("rsync"), "rsync yok")
class KdeAyar(unittest.TestCase):
    def setUp(self):
        gecici = tempfile.TemporaryDirectory()
        self.addCleanup(gecici.cleanup)
        self.ev    = Path(gecici.name)
        self.depo  = KOK / ".dots/.config"
        self.canli = self.ev / ".config"

    def kos(self, yaz, **ortam):
        sonuc = subprocess.run(
            ["bash", "-c", KOMUT, "kde", str(KOK), str(yaz)],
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

    def test_panel_istenirse_yerlesim_bastan_kurulur(self):
        self.kullan()
        self.kos(1, PANEL="1")
        self.assertEqual((self.canli / YERLESIM).read_bytes(), (self.depo / YERLESIM).read_bytes())
        self.assertIn("Height=100", (self.canli / "yakuakerc").read_text())


if __name__ == "__main__":
    unittest.main()
