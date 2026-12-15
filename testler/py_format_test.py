#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""py_format parantez açma denetimi: python3 testler/py_format_test.py (depo kökünden; ağ ve dosya yazımı yok).

Sınırı aşan satırın parantezi öğelerine açılır. Kavrayışta öğe for/if yan tümcesidir: hedefteki virgül (`for a, b in`) satırı
bölmez, koşullu ifadenin if'i yan tümce sayılmaz, sıradan çağrı virgülden açılmaya devam eder.
"""

from importlib.machinery import SourceFileLoader
from pathlib             import Path
import importlib.util, unittest

ARAC = Path(__file__).resolve().parent.parent / ".dots/.local/bin/py_format"
pf   = importlib.util.module_from_spec(importlib.util.spec_from_loader("py_format", SourceFileLoader("py_format", str(ARAC))))
pf.__spec__.loader.exec_module(pf)

UZUN = "x" * 150  # satır sınırını (LIMIT 160) her durumda aşar


def ac(metin):
    """Parantez açma adımını sabit noktaya dek uygular; ikinci koşu değiştirmemeli."""
    satirlar = pf.explode_visual_brackets(metin.splitlines(keepends=True))
    assert pf.explode_visual_brackets(list(satirlar)) == satirlar, "ikinci koşu değiştirdi"
    return "".join(satirlar)


class ParantezAcma(unittest.TestCase):
    def test_ureteci_yan_tumceden_boler(self):
        self.assertEqual(
            ac(f"y = set().union(*(f({UZUN}) for first, stop in pairwise(starts)))\n"),
            f"y = set().union(*(\n    f({UZUN})\n    for first, stop in pairwise(starts)\n))\n",
        )

    def test_liste_kavrayisi_suzgecle(self):
        self.assertEqual(
            ac(f"y = [g({UZUN}) for a, b in items if a and b]\n"),
            f"y = [\n    g({UZUN})\n    for a, b in items\n    if a and b\n]\n",
        )

    def test_kosullu_ifade_yan_tumce_degil(self):
        self.assertEqual(
            ac(f"y = [g({UZUN}) if a else h(a) for a in items]\n"),
            f"y = [\n    g({UZUN}) if a else h(a)\n    for a in items\n]\n",
        )

    def test_sozluk_ve_async(self):
        self.assertEqual(
            ac(f"y = {{k: g({UZUN}) async for k, v in akis()}}\n"),
            f"y = {{\n    k: g({UZUN})\n    async for k, v in akis()\n}}\n",
        )

    def test_cagri_virgulden_acilir(self):
        self.assertEqual(
            ac(f"y = f({UZUN}, b, c)\n"),
            f"y = f(\n    {UZUN},\n    b,\n    c\n)\n",
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
