#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""Kabuk.sh boş ve bozuk ev dizininde koşar: bozuk olan onarılır, kullanıcının dosyası yedeklenir, ikinci koşu hiçbir şey değiştirmez.
Ağ yoktur: curl, vim ve `git clone` yerine geçenler gerçeklerinin yazdığı dosyaları yazar."""

from pathlib import Path
import os, re, subprocess, tempfile, unittest

DEPO   = Path(__file__).resolve().parents[1]
DOTS   = DEPO / ".dots"
OMZ    = ".oh-my-zsh"
CUSTOM = f"{OMZ}/custom/plugins"
SAHTE  = {
    "curl" : """#!/bin/bash
case "$*" in
    *ohmyzsh*) echo '[ ! -e "$ZSH" ] || exit 1; mkdir -p "$ZSH/custom/plugins"; echo omz > "$ZSH/oh-my-zsh.sh"; [ -e ~/.zshrc ] || echo sablon > ~/.zshrc' ;;
    *) exit 22 ;;
esac
""",
    "git"  : """#!/bin/bash
[ "$1" = clone ] || exec /usr/bin/git "$@"
H=${!#}; [ ! -e "$H" ] || exit 128
/usr/bin/git init -q "$H" && cd "$H" && echo eklenti > "${H##*/}.plugin.zsh" && /usr/bin/git add . && /usr/bin/git -c user.name=a -c user.email=a@b commit -qm a
""",
    "vim"  : """#!/bin/bash
mkdir -p ~/.vim/autoload ~/.vim/plugged/vim-lsp-settings/installer ~/.vim/plugged/fzf/bin
[ -s ~/.vim/autoload/plug.vim ] || echo 'function! plug#begin' > ~/.vim/autoload/plug.vim
cd ~/.vim/plugged
[ -e vim-surround ] || { mkdir vim-surround; echo x > vim-surround/a; }
[ -e fzf/bin/fzf ] || { echo x > fzf/bin/fzf; chmod +x fzf/bin/fzf; }
echo 'mkdir -p venv/bin; ln -sf /usr/bin/python3 venv/bin/python3' > vim-lsp-settings/installer/install-pylsp-all.sh
"""
}


class Kabuk(unittest.TestCase):
    def setUp(self):
        klasor = tempfile.TemporaryDirectory()
        self.addCleanup(klasor.cleanup)
        self.ev, self.bin = Path(klasor.name) / "ev", Path(klasor.name) / "bin"
        self.ev.mkdir()
        self.bin.mkdir()
        for ad, metin in SAHTE.items():
            (self.bin / ad).write_text(metin)
            (self.bin / ad).chmod(0o755)

    def kos(self):
        ortam = {"HOME" : str(self.ev), "PATH" : f"{self.bin}:/usr/bin:/bin", "LANG" : "C.UTF-8", "TMPDIR" : str(self.bin)}
        sonuc = subprocess.run(["bash", str(DEPO / "Kabuk.sh")], env=ortam, capture_output=True, text=True, stdin=subprocess.DEVNULL)
        self.assertEqual(sonuc.returncode, 0, sonuc.stdout + sonuc.stderr)

        return sonuc.stdout

    def yaz(self, yol, metin="x"):
        dosya = self.ev / yol
        dosya.parent.mkdir(parents=True, exist_ok=True)
        dosya.write_text(metin)

        return dosya

    def klon(self, yol, adres):
        klasor = self.ev / yol
        self.yaz(f"{yol}/{klasor.name}.plugin.zsh")
        for komut in (["init", "-q"], ["remote", "add", "origin", adres], ["add", "."], ["-c", "user.name=a", "-c", "user.email=a@b", "commit", "-qm", "a"]):
            subprocess.run(["git", "-C", str(klasor), *komut], check=True)

        return klasor

    def hal(self):
        "Bağ hedefiyle, dosya içeriği ve yazılma anıyla; git ayarı aynı değerle yeniden yazılır, dil sunucusu her koşuda güncellenir."
        return {
            str(y.relative_to(self.ev)) : os.readlink(y) if y.is_symlink() else (y.read_bytes(), y.name != ".gitconfig" and y.stat().st_mtime_ns)
            for y in self.ev.rglob("*") if (y.is_symlink() or y.is_file()) and "vim-lsp-settings" not in str(y)
        }

    def yedek(self):
        return next(iter(self.ev.glob("kabuk-yedek-*")), None)

    def saglam(self):
        for ad in re.search(r"^DOTS=\((.*)\)$", (DEPO / "Kabuk.sh").read_text(), re.M)[1].split():
            self.assertEqual((self.ev / ad).read_bytes(), (DOTS / ad).read_bytes(), ad)

        self.assertEqual((self.ev / OMZ / "oh-my-zsh.sh").read_text(), "omz\n")
        for ad in ("zsh-syntax-highlighting", "zsh-autosuggestions", "fzf-tab"):
            self.assertTrue((self.ev / CUSTOM / ad / f"{ad}.plugin.zsh").read_text(), ad)

    def test_bos_ev_ve_ikinci_kosu(self):
        cikti = self.kos()
        self.saglam()
        self.assertIsNone(self.yedek(), cikti)
        once = self.hal()
        self.assertNotIn("yedek", self.kos())
        sonra = self.hal()
        self.assertEqual({ad for ad in once.keys() | sonra.keys() if once.get(ad) != sonra.get(ad)}, set())

    def test_kullanicinin_dosyasi_yedeklenir(self):
        self.yaz(".zshrc", "alias benim=1\n")
        self.yaz(f"{OMZ}/oh-my-zsh.sh", "omz\n")
        cikti = self.kos()
        self.saglam()
        self.assertEqual((self.yedek() / ".zshrc").read_text(), "alias benim=1\n")
        self.assertIn(self.yedek().name, cikti)

    def test_bozuk_kurulum_onarilir(self):
        "Yarım Oh My Zsh, boş ve commit'siz klon, silinmiş dosya, boş vim-plug, kırık bağ ve ölü sanal ortam."
        self.yaz(f"{CUSTOM}/benim/benim.plugin.zsh", "benim")
        self.yaz(f"{CUSTOM}/fzf-tab/fzf-tab.plugin.zsh", "")
        (self.ev / CUSTOM / "zsh-autosuggestions").mkdir()
        (self.klon(".vim/plugged/vim-surround", "x") / "vim-surround.plugin.zsh").unlink()
        (self.klon(".vim/plugged/listede-yok", "x") / "listede-yok.plugin.zsh").unlink()
        self.yaz(".vim/autoload/plug.vim", "404: Not Found")
        baglar = self.ev / ".local/bin"
        baglar.mkdir(parents=True)
        for ad, hedef in (("fd", "/yok/fdfind"), ("bat", "/yok/baska"), ("fzf", "/yok/.fzf/bin/fzf")):
            (baglar / ad).symlink_to(hedef)

        ortam = self.ev / ".local/share/vim-lsp-settings/servers/pylsp-all/venv"
        (ortam / "bin").mkdir(parents=True)
        (ortam / "bin/python3").symlink_to("/yok/python3")
        (ortam / "eski").write_text("x")
        self.kos()
        self.saglam()
        self.assertEqual((self.ev / CUSTOM / "benim/benim.plugin.zsh").read_text(), "benim")
        self.assertEqual((self.ev / ".vim/plugged/vim-surround/a").read_text(), "x\n")
        self.assertTrue((self.ev / ".vim/plugged/listede-yok").is_dir())
        self.assertIn("plug#begin", (self.ev / ".vim/autoload/plug.vim").read_text())
        self.assertEqual({y.name : os.readlink(y) for y in baglar.iterdir()}, {"bat" : "/yok/baska", "fzf" : str(self.ev / ".vim/plugged/fzf/bin/fzf")})
        self.assertFalse((ortam / "eski").exists())

    def test_kalkan_eklenti(self):
        "Eski .zshrc'mizin eklentisi silinir; değiştirilmiş, başka yerden gelmiş ve başkasının .zshrc'sindeki kalır."
        ad, adres = f"{CUSTOM}/zsh-completions", "https://github.com/zsh-users/zsh-completions"
        bizim     = "# Bu Araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.\nplugins=(zsh-completions)\n"
        for durum, zshrc, kaynak, degisti, kalir in (
            ("silinir", bizim, adres, False, False), ("değişmiş", bizim, adres, True, True), ("başka kaynak", bizim, "https://a.b/c", False, True),
            ("başkasının", "plugins=(zsh-completions)\n", adres, False, True), ("listede yok", bizim.replace("zsh-completions", "git"), adres, False, True)
        ):
            with self.subTest(durum):
                subprocess.run(["rm", "-rf", str(self.ev)], check=True)
                self.yaz(f"{OMZ}/oh-my-zsh.sh", "omz\n")
                self.yaz(".zshrc", zshrc)
                klasor = self.klon(ad, kaynak)
                if degisti:
                    (klasor / "yeni").write_text("x")

                self.kos()
                self.assertEqual(klasor.exists(), kalir)


if __name__ == "__main__":
    unittest.main()
