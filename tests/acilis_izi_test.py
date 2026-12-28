#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""acilis_izi denetimi: python3 tests/acilis_izi_test.py (depo kökünden; root gerekmez).

--taban yolları kullanıcı ad alanında (unshare -rm) koşar: /boot, /var/lib ve /etc/crypttab geçici dizinlerle örtülür,
dpkg, pacman, lsblk ve unmkinitramfs PATH'teki sahteleridir. Gerçek /boot'a ve sisteme hiçbir şey yazılmaz.
mkinitcpio yolu gerçek lsinitcpio ile, elle kurulan küçük bir cpio üzerinde denenir (lsinitcpio yoksa atlanır).
"""

from importlib.machinery import SourceFileLoader
from pathlib             import Path
import importlib.util, io, os, platform, shutil, subprocess, sys, tarfile, tempfile, unittest

ARAC  = Path(__file__).resolve().parent.parent / ".dots/.local/bin/acilis_izi"
ai    = importlib.util.module_from_spec(importlib.util.spec_from_loader("acilis_izi", SourceFileLoader("acilis_izi", str(ARAC))))
SURUM = platform.release()
BASH  = shutil.which("bash")
ai.__spec__.loader.exec_module(ai)


def cpio(agac):
    """newc biçiminde sıkıştırılmamış cpio: {yol: bayt}; üst dizinler kendiliğinden eklenir."""
    dizinler = sorted({str(Path(y).parents[i]) for y in agac for i in range(len(Path(y).parents) - 1)})
    girdiler = [(d, 0o40755, b"") for d in dizinler] + [(y, 0o100755, b) for y, b in sorted(agac.items())]
    cikti    = b""
    for no, (ad, kip, veri) in enumerate(girdiler + [("TRAILER!!!", 0, b"")], 1):
        adb    = ad.encode() + b"\0"
        alan   = [no, kip, 0, 0, 1, 0, len(veri), 0, 0, 0, 0, len(adb), 0]
        bas    = b"070701" + b"".join(b"%08X" % x for x in alan) + adb
        cikti += bas + b"\0" * (-len(bas) % 4) + veri + b"\0" * (-len(veri) % 4)

    return cikti


def sahte(dizin, ad, govde):
    yol = Path(dizin, ad)
    yol.write_text(f"#!{BASH}\n{govde}\n")
    yol.chmod(0o755)


class AdAlani(unittest.TestCase):
    """Her test bir /boot ağacı kurar, aracı ad alanında --taban ile koşar."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="acilis-izi-test-"))
        self.addCleanup(shutil.rmtree, self.tmp)
        for d in ("boot", "varlib", "bin", "initcpio"):
            (self.tmp / d).mkdir()

        (self.tmp / "crypttab").write_text("# <target name> <source device> <key file> <options>\n")
        self.lsblk("disk\npart")

    def lsblk(self, turler):
        sahte(self.tmp / "bin", "lsblk", f"printf '%s\\n' {' '.join(turler.split())}")

    def dosya(self, yol, veri):
        y = self.tmp / "boot" / yol
        y.parent.mkdir(parents=True, exist_ok=True)
        y.write_bytes(veri)
        return y

    def kos(self, *arg, yol_ek=True, initcpio=False):
        # Bağlama var olan dosyanın üstüne yapılır; Docker ve CT'de crypttab yoktur
        if not Path("/etc/crypttab").exists():
            self.skipTest("/etc/crypttab yok")

        baglar = [("boot", "/boot"), ("varlib", "/var/lib"), ("crypttab", "/etc/crypttab")]
        if initcpio:
            baglar.append(("initcpio", "/usr/lib/initcpio"))

        betik  = "set -e\n" + "".join(f"mount --bind {self.tmp / k} {h}\n" for k, h in baglar)
        yol    = f"{self.tmp / 'bin'}" + (":" + os.environ["PATH"] if yol_ek else "")
        betik += f'exec env PATH="{yol}" NO_COLOR=1 COLUMNS=220 {sys.executable} {ARAC} {" ".join(arg)}\n'
        s      = subprocess.run(["unshare", "-rm", "sh", "-c", betik], capture_output=True, text=True)
        return s.returncode, s.stdout + s.stderr

    def taban_var(self):
        return (self.tmp / "varlib/acilis-izi/boot.sha256").exists()


@unittest.skipUnless(shutil.which("lsinitcpio") and Path(f"/usr/lib/modules/{SURUM}/vmlinuz").exists(), "mkinitcpio ve /usr/lib/modules çekirdeği gerekli")
class Arch(AdAlani):
    """pacman + mkinitcpio + limine düzeni (CachyOS): çekirdek /usr/lib/modules'tan kopya, sahte pacman yalnız mikrokodu sahiplenir."""

    def setUp(self):
        super().setUp()
        self.qkk = self.tmp / "qkk"
        self.qkk.write_text("")
        sahte(self.tmp / "bin", "pacman", f'case "$1" in -Ql) echo "intel-ucode /boot/intel-ucode.img"; echo "filesystem /boot/";; -Qkk) cat {self.qkk};; esac')
        self.dosya("intel-ucode.img", b"mikrokod")
        self.dosya("limine.conf", b"timeout: 3\n")
        self.cekirdek = self.dosya("mid/linux-cachyos/vmlinuz", Path(f"/usr/lib/modules/{SURUM}/vmlinuz").read_bytes())
        self.dosya("mid/linux-cachyos/initramfs", cpio({
            "init_functions"                       : Path("/usr/lib/initcpio/init_functions").read_bytes(),
            "usr/bin/busybox"                      : Path("/usr/lib/initcpio/busybox").read_bytes(),
            "usr/bin/kmod"                         : Path("/usr/bin/kmod").read_bytes(),
            f"usr/lib/modules/{SURUM}/modules.dep" : b"uretilen\n",
            "buildconfig"                          : b"HOOKS=(base)\n",
        }))  # yapı aynı, kopya ikinci kez açılmaz
        self.dosya("mid/limine_history/initramfs_sha256_ab", (self.tmp / "boot/mid/linux-cachyos/initramfs").read_bytes())
        limine = bytearray(Path("/usr/share/limine/BOOTX64.EFI").read_bytes())
        i      = limine.find(ai.LIMINE) + len(ai.LIMINE)
        limine[i:i + 128] = b"ab" * 64  # enroll-config'in gömdüğü ayar özeti
        self.limine = self.dosya("EFI/limine/limine_x64.efi", bytes(limine))
        self.dosya("EFI/BOOT/BOOTX64.EFI", b"MZ eski yedek")
        self.dosya("EFI/cachyos/fwupdx64.efi", b"MZ eski fwupd")  # fwupd yalnız güncelleme kurarken kopyalar: eski kalır

    def test_temiz(self):
        kod, cikti = self.kos("--taban")
        self.assertEqual(kod, 0, cikti)
        self.assertIn("kökteki asıllarıyla tutarlı", cikti)
        self.assertIn("Disk şifreli değil", cikti)
        self.assertIn("çekirdek: 1 dosya", cikti)
        self.assertIn("EFI: 1 dosya", cikti)
        self.assertIn("mid/linux-cachyos/initramfs: 3 dosya kökteki eşiyle aynı, 0 farklı, 0 eşsiz", cikti)
        self.assertIn("ile aynı içerik", cikti)
        self.assertIn("EFI/BOOT/BOOTX64.EFI: paket kaynağı bulunamadı", cikti)
        self.assertIn("/boot/limine.conf hiçbir pakete ait değil", cikti)
        if Path("/usr/lib/fwupd/efi/fwupdx64.efi").exists():
            self.assertIn("fwupdx64.efi: paketteki sürümden (/usr/lib/fwupd/efi) farklı, eski kopya olabilir", cikti)

        self.assertTrue(self.taban_var())

    def test_cekirdek_degisti(self):
        b = bytearray(self.cekirdek.read_bytes())
        b[4096] ^= 1
        self.cekirdek.write_bytes(bytes(b))
        kod, cikti = self.kos("--taban")
        self.assertEqual(kod, 1, cikti)
        self.assertIn("vmlinuz: kökteki asılından", cikti)
        self.assertIn("KAYDEDİLMEDİ", cikti)
        self.assertFalse(self.taban_var())

    def test_limine_kodu_degisti(self):
        b = bytearray(self.limine.read_bytes())
        b[0x2000] ^= 1
        self.limine.write_bytes(bytes(b))
        kod, cikti = self.kos("--taban")
        self.assertEqual(kod, 1, cikti)
        self.assertIn("limine_x64.efi paketteki kopyadan (/usr/share/limine) farklı", cikti)

    def test_pacman_ozet_uyusmazligi(self):
        self.qkk.write_text("warning: intel-ucode: /boot (Permissions mismatch)\n"
                            "warning: intel-ucode: /boot/intel-ucode.img (SHA256 checksum mismatch)\n")
        kod, cikti = self.kos("--taban")
        self.assertEqual(kod, 1, cikti)
        self.assertIn("pacman: /boot/intel-ucode.img (SHA256 checksum mismatch)", cikti)
        self.assertNotIn("Permissions", cikti)

    def test_luks_varsa_sifreli_metin(self):
        self.lsblk("disk part crypt")
        kod, cikti = self.kos("--taban")
        self.assertEqual(kod, 0, cikti)
        self.assertIn("şifreli diskteki asıllarıyla tutarlı", cikti)
        self.assertNotIn("Disk şifreli değil", cikti)


class Debian(AdAlani):
    """dpkg + initramfs-tools düzeni: sahte dpkg çekirdeği sahiplenir, sahte unmkinitramfs hazır ağacı açar."""

    def setUp(self):
        super().setUp()
        self.verify = self.tmp / "verify"
        self.verify.write_text("")
        sahte(
            self.tmp / "bin",
            "dpkg",
            f'case "$1" in -S) echo "linux-image-6.1.0-9-amd64: /boot";; --verify) cat {self.verify};; -L) echo /boot; echo /boot/vmlinuz-6.1.0-9-amd64;; esac'
        )
        self.agac = self.tmp / "agac"
        sahte(self.tmp / "bin", "unmkinitramfs", f'mkdir -p "$2/main" && cp -a {self.agac}/. "$2/main/"')
        self.dosya("vmlinuz-6.1.0-9-amd64", b"paket cekirdegi")
        self.dosya("initrd.img-6.1.0-9-amd64", b"sahte unmkinitramfs okumaz")
        # initramfs-tools'un init ve scripts/ kaynağı: kökte aynı adla yoktur, içerik kaynak dizininde aranır
        (self.tmp / "initcpio/init").write_text("#!/bin/sh\necho debian init\n")
        (self.tmp / "initcpio/local").write_text("mountroot() { :; }\n")
        for rel, veri in {
            "init"                                 : b"#!/bin/sh\necho debian init\n",
            "scripts/local"                        : b"mountroot() { :; }\n",
            "usr/bin/kmod"                         : Path("/usr/bin/kmod").read_bytes(),
            "conf/initramfs.conf"                  : b"MODULES=most\n",
            f"usr/lib/modules/{SURUM}/modules.dep" : b"uretilen\n",
        }.items():
            y = self.agac / rel
            y.parent.mkdir(parents=True, exist_ok=True)
            y.write_bytes(veri)

    def test_temiz(self):
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 0, cikti)
        self.assertIn("initrd.img-6.1.0-9-amd64: 3 dosya kökteki eşiyle aynı, 0 farklı, 0 eşsiz", cikti)
        self.assertNotIn("vmlinuz-6.1.0-9-amd64", cikti)  # paketin dosyası: dpkg doğrular, çekirdek adımı atlar

    def test_kaynaktaki_kopya_eslesir(self):
        # klibc ve busybox kısa komutları kökteki aynı adlı ikiliden farklıdır ama kaynak dizinindeki kopyayla aynıdır
        (self.agac / "usr/bin/kmod").write_bytes(b"klibc kmod")
        (self.tmp / "initcpio/kmod").write_bytes(b"klibc kmod")
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 0, cikti)
        self.assertIn("3 dosya kökteki eşiyle aynı, 0 farklı, 0 eşsiz", cikti)

    def test_dpkg_dogrulama_hatasi(self):
        self.verify.write_text("??5??????   /boot/vmlinuz-6.1.0-9-amd64\n")
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 1, cikti)
        self.assertIn("dpkg: ??5?????? /boot/vmlinuz-6.1.0-9-amd64", cikti)

    def deb(self, cekirdek):
        """Sahte depo: apt-get download boş .deb bırakır, dpkg-deb içinde verilen çekirdeğin olduğu tar'ı döker."""
        tar = self.tmp / "deb.tar"
        with tarfile.open(tar, "w") as t:
            bilgi      = tarfile.TarInfo("./boot/vmlinuz-6.1.0-9-amd64")
            bilgi.size = len(cekirdek)
            t.addfile(bilgi, io.BytesIO(cekirdek))

        sahte(self.tmp / "bin", "dpkg-query", "printf 6.1.0-9")
        sahte(self.tmp / "bin", "apt-get", 'touch "linux-image-6.1.0-9-amd64_${3#*=}_amd64.deb"')
        sahte(self.tmp / "bin", "dpkg-deb", f"cat {tar}")
        self.verify.write_text("??5??????   /boot/vmlinuz-6.1.0-9-amd64\n")

    def test_imzali_cekirdek_deb_ile_ayni(self):
        # TUXEDO: md5sums imzasız çekirdeğin, .deb'deki ve kurulu çekirdek imzalı: depodaki .deb'le aynıysa sorun değil
        self.deb(b"paket cekirdegi")
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 0, cikti)
        self.assertIn("vmlinuz-6.1.0-9-amd64: paketin md5 kaydından farklı, depodaki .deb'in içindekiyle aynı", cikti)

    def test_imzali_cekirdek_deb_den_farkli(self):
        self.deb(b"depodaki cekirdek")
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 1, cikti)
        self.assertIn("dpkg: ??5?????? /boot/vmlinuz-6.1.0-9-amd64", cikti)

    def test_initramfs_ikili_degisti(self):
        (self.agac / "usr/bin/kmod").write_bytes(b"\x7fELF kurcalanmis")
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 1, cikti)
        self.assertIn("usr/bin/kmod kökteki eşinden farklı", cikti)

    def test_initramfs_essiz_betik(self):
        (self.agac / "scripts/init-top").mkdir()
        (self.agac / "scripts/init-top/parola").write_text("cat /dev/console > /tmp/p\n")
        kod, cikti = self.kos("--taban", initcpio=True)
        self.assertEqual(kod, 1, cikti)
        self.assertIn("scripts/init-top/parola kökte eşi yok", cikti)


class AracYok(AdAlani):
    """Paket yöneticisi ve initramfs açıcısı yok: adımlar atlanır, betik düşmez, taban yine kaydedilir."""

    def test_atlanir(self):
        self.dosya("initramfs-linux.img", b"acilamaz")
        kod, cikti = self.kos("--taban", yol_ek=False)
        self.assertEqual(kod, 0, cikti)
        self.assertIn("atlandı: paket kaydıyla doğrulama: dpkg ya da pacman yok", cikti)
        self.assertIn("atlandı: initramfs içeriği", cikti)
        self.assertIn("2 adım atlandı", cikti)
        self.assertTrue(self.taban_var())


class Rapor(AdAlani):
    """LUKS'suz cihazda özetteki LUKS satırı ve çizelge notu çıkmaz, düz disk notu çıkar."""

    def test_luks_yok(self):
        kod, cikti = self.kos("-g", "1")
        self.assertEqual(kod, 0, cikti)
        self.assertNotIn("LUKS olayı", cikti)
        self.assertNotIn("LUKS parolası initramfs'te sorulur", cikti)
        self.assertIn("Disk şifreli değil", cikti)

    def test_luks_var(self):
        (self.tmp / "crypttab").write_text("luks-kok UUID=1 none luks\n")
        kod, cikti = self.kos("-g", "1")
        self.assertEqual(kod, 0, cikti)
        self.assertIn("LUKS olayı", cikti)
        self.assertNotIn("Disk şifreli değil", cikti)


class Wtmp(unittest.TestCase):
    """util-linux last ve wtmpdb last çıktısı aynı desenle okunur; ikisi de yoksa liste boş."""

    UTIL   = ("reboot   system boot  6.1.0 2026-12-09T13:45:41+03:00   still running\n"
              "shutdown system down  6.1.0 2026-12-09T13:45:15+03:00 - 2026-12-09T13:45:41+03:00  (00:00)\n"
              "reboot   system boot  6.1.0 2026-12-06T01:57:41+03:00 - 2026-12-09T13:45:15+03:00 (3+11:47)\n"
              "reboot   system boot  6.1.0 2026-12-05T10:00:00+03:00 - crash                     (00:10)\n"
              "\nwtmp begins Mon Dec  1 00:00:00 2026\n")
    WTMPDB = ("reboot   system boot  6.14.0-15-generic 2026-12-09T13:45:41+03:00 - still running\n"
              "reboot   system boot  6.14.0-15-generic 2026-12-06T01:57:41+03:00 - 2026-12-09T13:45:15+03:00 (3+11:47)\n")

    def oku(self, ciktilar):
        eski   = ai.kos
        ai.kos = lambda *k: ciktilar.get(k[0] if k[0] != "wtmpdb" else "wtmpdb", "")
        try:
            return ai.wtmp(ai.datetime(2026, 12, 1))
        finally:
            ai.kos = eski

    def test_util_linux(self):
        a = self.oku({"last" : self.UTIL})
        self.assertEqual([x["son"] for x in a], ["sürüyor", 26.0, "crash"])

    def test_wtmpdb(self):
        a = self.oku({"last" : "", "wtmpdb" : self.WTMPDB})
        self.assertEqual([x["son"] for x in a], ["sürüyor", None])
        self.assertEqual(a[1]["bit"], ai.datetime(2026, 12, 9, 13, 45, 15))

    def test_ikisi_de_yok(self):
        self.assertEqual(self.oku({}), [])


class Efi(unittest.TestCase):

    def test_limine_ozeti_sifirlanir(self):
        with tempfile.NamedTemporaryFile() as f:
            f.write(b"x" + ai.LIMINE + b"cd" * 64 + b"\0son")
            f.flush()
            self.assertEqual(ai.efi_icerik(f.name), b"x" + ai.LIMINE + b"0" * 128 + b"\0son")

    def test_pe_imza(self):
        pe = bytearray(0x200)
        pe[0x3C:0x40] = (0x80).to_bytes(4, "little")
        pe[0x80:0x84] = b"PE\0\0"
        pe[0x98:0x9A] = b"\x0b\x02"  # PE32+: veri dizinleri 0x98 + 112
        self.assertFalse(ai.pe_imzali(bytes(pe)))
        pe[0x98 + 112 + 36:0x98 + 112 + 40] = (1024).to_bytes(4, "little")
        self.assertTrue(ai.pe_imzali(bytes(pe)))


if __name__ == "__main__":
    unittest.main()
