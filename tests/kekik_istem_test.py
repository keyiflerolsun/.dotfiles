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

    def ciz(self, komut="true", **ortam):
        "Etkileşimli zsh'i uçbirimde açar, istemi iki kez çizdirir; renk dizisi ayıklanmış çıktı döner."
        (self.ev / ".zshrc").write_text(f"PS1=; source {ISTEM}\n")
        ana, uc = pty.openpty()
        surec   = subprocess.Popen(["zsh", "-i"], cwd=self.depo, env={**self.env, **ortam}, stdin=uc, stdout=uc, stderr=uc, start_new_session=True)
        os.close(uc)
        # Takılan istem testi bekletmesin
        sure = threading.Timer(15, surec.kill)
        sure.start()
        self.addCleanup(sure.cancel)
        os.write(ana, f"{komut}\nexit\n".encode())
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

    def kaydet(self, metin):
        (self.depo / "a").write_text(metin)
        self.git("add", "a")
        self.git("-c", "user.name=a", "-c", "user.email=a@b", "commit", "-qm", metin)

    def test_hazir_ve_degisen_dosya_ayri_sayilir(self):
        self.kaydet("1")
        (self.depo / "a").write_text("2")
        self.git("add", "a")
        (self.depo / "a").write_text("3")
        (self.depo / "b").write_text("yeni")
        self.assertIn(" \uf00c 1 \uf040 2 ", self.ciz())

    def test_suren_islem_ve_cakisma(self):
        "Alt klasörde ve worktree'de de görünür; rebase sürerken dalın adı kalır."
        self.env |= {"GIT_AUTHOR_NAME" : "a", "GIT_AUTHOR_EMAIL" : "a@b", "GIT_COMMITTER_NAME" : "a", "GIT_COMMITTER_EMAIL" : "a@b", "GIT_EDITOR" : "true"}
        self.git("checkout", "-qb", "ana")
        self.kaydet("1")
        self.git("checkout", "-qb", "dal")
        self.kaydet("2")
        self.git("checkout", "-q", "ana")
        self.kaydet("3")
        self.git("worktree", "add", "-q", "../agac", "dal")
        ana = self.depo
        for yer, komut, bitir, beklenen in (
            (ana, ("merge", "dal"), ("merge", "--abort"), " ana merge \uf071 1 "), (
                self.ev / "agac",
                ("rebase", "ana"),
                ("rebase", "--abort"),
                " dal rebase 1/1 \uf071 1 "
            ),
            (ana, ("cherry-pick", "dal"), ("cherry-pick", "--abort"), " ana cherry-pick \uf071 1 "), (
                ana,
                ("bisect", "start"),
                ("bisect", "reset"),
                " ana bisect "
            )
        ):
            with self.subTest(komut):
                self.depo = yer
                subprocess.run(["git", *komut], cwd=yer, env=self.env, capture_output=True)
                (yer / "alt").mkdir(exist_ok=True)
                self.assertIn(beklenen, self.ciz("cd alt"))
                self.git(*bitir)

    def test_kopuk_commit_etiketiyle(self):
        self.kaydet("1")
        self.git("checkout", "-q", "--detach")
        self.assertRegex(self.ciz(), "\ue0a0 [0-9a-f]{7} ")
        self.git("tag", "v1%n")
        self.assertIn("\uf02b v1%n ", self.ciz())

    def test_uzun_komutun_suresi(self):
        for sure, beklenen in ((9, None), (12, "12 sn"), (75, "1 dk 15 sn"), (3720, "1 sa 2 dk")):
            with self.subTest(sure):
                cikti = self.ciz(f"(( SECONDS += {sure} ))")
                self.assertIn(f"\uf017 {beklenen} ", cikti) if beklenen else self.assertNotIn("\uf017", cikti)


if __name__ == "__main__":
    unittest.main()
