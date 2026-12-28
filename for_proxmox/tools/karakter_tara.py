# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""Metin dosyalarında bozuk karakter arar: geçersiz UTF-8, U+FFFD ve çift kodlanmış Türkçe (UTF-8 baytları Latin-1/CP1252 ile okunmuş).

Yalnız okur. Kullanım: python3 -I karakter_tara.py [kök ...]   (stdin'den de koşar: ssh host python3 -I - < karakter_tara.py)
Çıktı: "<tür>\t<yol>:<satır>\t<kısa örnek>"; bulgu yoksa yalnız özet satırı.
"""

import os, re, sys

KOKLER = sys.argv[1:] or ["/etc", "/root", "/home", "/usr/local/bin", "/usr/local/lib", "/usr/local/sbin", "/opt", "/srv"]
ATLA   = {
    ".git",
    "node_modules",
    ".venv",
    "venv",
    "__pycache__",
    "site-packages",
    "dist-packages",
    ".cache",
    ".npm",
    ".local",
    "overlay2",
    "containers",
    "volumes",
    "image",
    "mongodb",
    "meili_data",
    "data.ms",
    "library",
    "upload",
    "thumbs",
    "encoded-video",
    "postgres",
    "pgdata",
    "ssl",
    "certs",
    "alternatives",
    "locale"
}
UZANTI = {
    ".png",
    ".jpg",
    ".jpeg",
    ".gif",
    ".webp",
    ".ico",
    ".woff",
    ".woff2",
    ".ttf",
    ".otf",
    ".gz",
    ".xz",
    ".zst",
    ".zip",
    ".tar",
    ".db",
    ".sqlite",
    ".sqlite3",
    ".so",
    ".pyc",
    ".bin",
    ".pdf",
    ".mp4",
    ".mp3",
    ".session",
    ".jsonl",
    ".log",
    ".pem",
    ".key",
    ".crt",
    ".der",
    ".p12",
    ".mo",
    ".gpg",
    ".kbx",
    ".bak",
    ".old"
}
EN_COK = 1_000_000
# Türkçe harfin UTF-8 baytları Latin-1/CP1252 ile yeniden okununca oluşan ikililer.
KARSI  = "".join(map(
    chr,
    [
        *range(0x80, 0xC0),
        0x152,
        0x153,
        0x160,
        0x161,
        0x178,
        0x17D,
        0x17E,
        0x2013,
        0x2014,
        *range(0x2018, 0x201F),
        0x2020,
        0x2021,
        0x2022,
        0x2026,
        0x2030,
        0x2039,
        0x203A,
        0x20AC,
        0x2122
    ]
))
CIFT   = re.compile("[" + chr(0xC3) + chr(0xC4) + chr(0xC5) + "][" + re.escape(KARSI) + "]")
YERINE = chr(0xFFFD)


def tara(yol: str) -> list[tuple[str, int, str]]:
    try:
        with open(yol, "rb") as dosya:
            veri = dosya.read(EN_COK + 1)
    except OSError:
        return []

    if len(veri) > EN_COK or b"\x00" in veri[:8192] or not any(b > 0x7F for b in veri):
        return []

    try:
        metin = veri.decode("utf-8")
    except UnicodeDecodeError as hata:
        satir = veri[: hata.start].count(b"\n") + 1
        return [("gecersiz-utf8", satir, veri[max(0, hata.start - 20) : hata.start + 20].decode("utf-8", "replace"))]

    bulgular = []
    for no, satir in enumerate(metin.splitlines(), 1):
        if YERINE in satir:
            bulgular.append(("U+FFFD", no, satir.strip()[:80]))
        elif CIFT.search(satir):
            bulgular.append(("cift-kodlama", no, satir.strip()[:80]))

    return bulgular


def main() -> None:
    sayi = dosya_sayisi = 0
    for kok in KOKLER:
        for dizin, alt, dosyalar in os.walk(kok):
            alt[:] = [ad for ad in alt if ad not in ATLA and not os.path.islink(os.path.join(dizin, ad))]
            for ad in dosyalar:
                yol = os.path.join(dizin, ad)
                if os.path.splitext(ad)[1].lower() in UZANTI or os.path.islink(yol) or not os.path.isfile(yol):
                    continue

                dosya_sayisi += 1
                for tur, satir, ornek in tara(yol)[:3]:
                    sayi += 1
                    print(f"{tur}\t{yol}:{satir}\t{ornek}")

    print(f"ozet\t{dosya_sayisi} dosya\t{sayi} bulgu")


if __name__ == "__main__":
    main()
