#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""zsh istemi denetimi: python3 tests/kekik_istem_test.py (depo kökünden; istem geçici depoda, gerçek zsh'te çizilir)."""

from pathlib import Path
import os, pty, re, shutil, subprocess, tempfile, threading, unittest

ISTEM = Path(__file__).resolve().parent.parent / ".dots/.config/zsh/kekik.zsh"


@unittest.skipUnless(shutil.which("zsh") and shutil.which("git"), "zsh ya da git yok")
class KekikIstem(unittest.TestCase):
    def setUp(self):
        gecici = tempfile.TemporaryDirectory()
        self.addCleanup(gecici.cleanup)
        self.ev   = Path(gecici.name)
        self.depo = self.ev / "depo"
        self.depo.mkdir()
        self.env  = {"PATH" : os.environ["PATH"], "HOME" : str(self.ev), "LANG" : "C.UTF-8", "TERM" : "xterm-256color", "COLORTERM" : "truecolor"}
        self.git("init", "-q")

    def git(self, *arg):
        subprocess.run(["git", *arg], cwd=self.depo, env=self.env, check=True, capture_output=True)

    def ciz(self, **ortam):
        "Etkileşimli zsh'i uçbirimde açar, istemi iki kez çizdirir; renk dizisi ayıklanmış çıktı döner."
        (self.ev / ".zshrc").write_text(f"PS1=; source {ISTEM}\n")
        ana, uc = pty.openpty()
        surec   = subprocess.Popen(["zsh", "-i"], cwd=self.depo, env={**self.env, **ortam}, stdin=uc, stdout=uc, stderr=uc, start_new_session=True)
        os.close(uc)
        # Takılan istem testi bekletmesin
        sure = threading.Timer(15, surec.kill)
        sure.start()
        self.addCleanup(sure.cancel)
        os.write(ana, b"true\nexit\n")
        cikti = b""
        try:
            while parca := os.read(ana, 4096):
                cikti += parca
        except OSError:  # süreç kapanınca uçbirim de kapanır
            pass

        os.close(ana)
        self.assertEqual(surec.wait(10), 0)

        return re.sub(r"\x1b(\[[0-9;?]*[A-Za-z]|[=>])", "", cikti.decode(errors="replace"))

    def test_dal_adi_oldugu_gibi_yazilir(self):
        for ad in ("x$(true>iz)", "x$(touch${IFS}iz)", "x`touch${IFS}iz`", "x%n", "x${HOME}"):
            with self.subTest(ad):
                self.git("checkout", "-q", "-b", ad)
                self.assertIn(f" {ad} ", self.ciz())
                self.assertEqual([y.name for y in self.ev.rglob("iz")], [])

    def test_kullanici_ve_cihaz_hep_gorunur(self):
        adlar = subprocess.run(["zsh", "-fc", "print -P '%n %m'"], capture_output=True, text=True, check=True).stdout.split()
        for ortam in ({}, {"SSH_CONNECTION" : "a 1 b 2"}, {"SSH_CONNECTION" : "a 1 b 2", "TMUX" : "x"}):
            with self.subTest(ortam):
                self.assertRegex(self.ciz(**ortam), " . ".join(map(re.escape, ["", *adlar, ""]))[2:-2])

    def test_sanal_ortam_adi_oldugu_gibi_yazilir(self):
        for ad in ("o$(true>iz)", "o$(touch${IFS}iz)", "o%n"):
            with self.subTest(ad):
                self.assertIn(f" {ad} ", self.ciz(VIRTUAL_ENV=f"/yok/{ad}"))
                self.assertEqual([y.name for y in self.ev.rglob("iz")], [])


if __name__ == "__main__":
    unittest.main()
