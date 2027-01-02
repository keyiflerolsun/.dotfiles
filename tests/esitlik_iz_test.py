#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""esitlik-iz: kabuk listesi Kabuk.sh ile aynı; ev sorgusu değişen, eksik ve sade evi ayırır; durmuş zamanlayıcı."""

from importlib.machinery import SourceFileLoader
from pathlib             import Path
import hashlib, importlib.util, re, subprocess, tempfile, unittest

KOK    = Path(__file__).resolve().parents[1]
loader = SourceFileLoader("esitlik_iz", str(KOK / "for_proxmox/host/esitlik-iz"))
iz     = importlib.util.module_from_spec(importlib.util.spec_from_loader("esitlik_iz", loader))
loader.exec_module(iz)


class EsitlikIz(unittest.TestCase):
    def test_kabuk_listesi_kurulumla_ayni(self):
        self.assertEqual(re.search(r"^DOTS=\((.*)\)", (KOK / "Kabuk.sh").read_text(), re.M)[1].split(), iz.KABUK)

    def test_ev_sorgusu(self):
        with tempfile.TemporaryDirectory() as kok:
            dolu, sade = Path(kok, "dolu"), Path(kok, "sade")
            (dolu / ".oh-my-zsh").mkdir(parents=True)
            sade.mkdir()
            (dolu / ".zshrc").write_text("deneme")
            sorgu = iz.EV_SORGU.replace("/root /home/*", f"{dolu} {sade}")
            sonuc = iz.dosyalar(subprocess.run(["sh", "-c", sorgu], capture_output=True, text=True).stdout)

        self.assertEqual(list(sonuc), [str(dolu)])
        self.assertEqual(sonuc[str(dolu)][".zshrc"], hashlib.md5(b"deneme").hexdigest()[:8])
        self.assertEqual(sonuc[str(dolu)][".vimrc"], "-")

    def test_durmus_zamanlayici(self):
        blok  = "Id={}.timer\nLoadState={}\nConditionResult={}\nConditionTimestampMonotonic={}\nSubState={}"
        birim = (
            ("bekleyen", "loaded", "yes", 5, "waiting"),
            ("kosan", "loaded", "yes", 5, "running"),
            ("durdurulan", "loaded", "yes", 5, "dead"),
            ("takilan", "loaded", "yes", 5, "elapsed"),
            ("kosulsuz", "loaded", "no", 5, "dead"),
            ("baslatilmamis", "loaded", "no", 0, "dead"),
            ("dusen", "loaded", "yes", 5, "failed"),
            ("kalkan", "not-found", "no", 0, "dead"),
        )
        cikti = "\n\n".join(blok.format(*b) for b in birim)
        self.assertEqual(iz.durmus(cikti + "\n"), ["durdurulan.timer", "takilan.timer", "baslatilmamis.timer"])
        self.assertEqual(iz.durmus(""), [])


if __name__ == "__main__":
    unittest.main()
