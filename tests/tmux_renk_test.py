# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""tmux'un dış terminale yazdığı renk: COLORTERM gelmeyen bağlantıda da 256 renkli terminalde tam renk, ötekilerde eski biçim."""

from pathlib import Path
import os, pty, select, shutil, subprocess, tempfile, time, unittest

KOK  = Path(__file__).resolve().parent.parent
RENK = r"printf '\033[38;2;120;170;230mKEKIK\033[0m\n'; echo ct=$COLORTERM; sleep 60"
TAM  = b"38;2;120;170;230"


@unittest.skipUnless(shutil.which("tmux"), "tmux kurulu değil")
class TmuxRenk(unittest.TestCase):
    def ekran(self, term: str) -> bytes:
        "Ayrı sunucuda depodaki ayarla açılan tmux'un `term` terminaline yazdığı baytlar."
        with tempfile.TemporaryDirectory() as ev:
            for ad in (".tmux.conf", ".tmux.conf.local"):
                shutil.copy(KOK / ".dots" / ad, ev)

            ortam = {"HOME" : ev, "PATH" : os.environ["PATH"], "TERM" : term, "LANG" : "C.UTF-8", "TMUX_TMPDIR" : ev, "SHELL" : "/bin/sh"}
            ana, uc = pty.openpty()
            istemci = subprocess.Popen(
                ["tmux", "-f", f"{ev}/.tmux.conf", "new", "-x", "100", "-y", "30"],
                stdin             = uc,
                stdout            = uc,
                stderr            = uc,
                env               = ortam,
                start_new_session = True
            )
            os.close(uc)
            try:
                # Ayarın arka plan betiği renk özelliğini açılıştan sonra yazar; istemci ondan sonra yeniden bağlanır
                self.oku(ana, 4)
                subprocess.run(["tmux", "detach-client"], env=ortam, check=False)
                istemci.wait(10)
                os.close(ana)
                ana, uc = pty.openpty()
                istemci = subprocess.Popen(["tmux", "new-window", RENK, ";", "attach"], stdin=uc, stdout=uc, stderr=uc, env=ortam, start_new_session=True)
                os.close(uc)

                return self.oku(ana, 4)
            finally:
                subprocess.run(["tmux", "kill-server"], env=ortam, check=False)
                istemci.wait(10)
                os.close(ana)

    def oku(self, uc: int, sure: float) -> bytes:
        veri, bitis = b"", time.monotonic() + sure
        while (kalan := bitis - time.monotonic()) > 0:
            if select.select([uc], [], [], kalan)[0]:
                try:
                    veri += os.read(uc, 65536)
                except OSError:
                    break

        return veri

    def test_256_renkli_terminalde_tam_renk(self):
        cikti = self.ekran("xterm-256color")
        self.assertIn(TAM, cikti)
        self.assertIn(b"ct=truecolor", cikti)

    def test_oteki_terminale_tam_renk_kodu_gitmez(self):
        for term in ("xterm", "linux"):
            with self.subTest(term):
                cikti = self.ekran(term)
                self.assertIn(b"KEKIK", cikti)
                self.assertNotIn(b"38;2;", cikti)


if __name__ == "__main__":
    unittest.main()
