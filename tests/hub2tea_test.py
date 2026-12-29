# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

from importlib.util import module_from_spec, spec_from_file_location
from pathlib        import Path
from unittest       import mock
import base64, unittest

MODUL_YOLU = Path(__file__).resolve().parent.parent / "for_proxmox" / "for_lxcs" / "hub2tea.py"


def modul_yukle():
    spec  = spec_from_file_location("hub2tea", MODUL_YOLU)
    modul = module_from_spec(spec)
    spec.loader.exec_module(modul)
    return modul


class Hub2TeaProfilTest(unittest.TestCase):
    def setUp(self):
        self.m              = modul_yukle()
        self.m.GH_KULLANICI = "ornek"
        self.m.GT_KULLANICI = "ornek"

    def test_web_adresi_sema_ekler(self):
        self.assertEqual(self.m.web_adresi("example.org"), "https://example.org")
        self.assertEqual(self.m.web_adresi("https://example.org"), "https://example.org")
        self.assertEqual(self.m.web_adresi("  http://example.org  "), "http://example.org")
        self.assertEqual(self.m.web_adresi(None), "")
        self.assertEqual(self.m.web_adresi("   "), "")

    def test_organizasyon_olusturur_ve_avatar_yukler(self):
        cagrilar = []

        def sahte_gh(yol):
            return 200, {
                "name"         : "Örnek Org",
                "description"  : " Açıklama ",
                "blog"         : "example.org",
                "location"     : "İstanbul",
                "email"        : "info@example.org",
                "public_repos" : 2,
                "avatar_url"   : "https://avatars.invalid/org.png",
            }

        def sahte_gt(yontem, yol, govde=None, sure=60):
            cagrilar.append((yontem, yol, govde))
            if yontem == "GET" and yol == "/orgs/OrnekOrg":
                return 404, "yok"

            if yontem == "POST" and yol == "/orgs":
                return 201, {}

            if yontem == "POST" and yol == "/orgs/OrnekOrg/avatar":
                return 204, None

            raise AssertionError(f"beklenmeyen çağrı: {yontem} {yol}")

        with mock.patch.object(self.m, "gh", side_effect=sahte_gh), \
             mock.patch.object(self.m, "gt", side_effect=sahte_gt), \
             mock.patch.object(self.m, "avatar_indir", return_value=b"PNGDATA"):
            sonuc = self.m.organizasyon_esitle("OrnekOrg", dene=False)

        self.assertEqual(sonuc, "org")
        self.assertEqual(cagrilar[1], ("POST", "/orgs", {
            "username"    : "OrnekOrg",
            "full_name"   : "Örnek Org",
            "description" : "Açıklama",
            "website"     : "https://example.org",
            "location"    : "İstanbul",
            "email"       : "info@example.org",
            "visibility"  : "public",
        }))
        self.assertEqual(cagrilar[2], ("POST", "/orgs/OrnekOrg/avatar", {
            "image" : base64.b64encode(b"PNGDATA").decode(),
        }))

    def test_mevcut_organizasyon_fark_varsa_guncellenir(self):
        cagrilar = []

        def sahte_gh(yol):
            return 200, {
                "name"         : "Yeni Ad",
                "description"  : "Yeni bio",
                "blog"         : "https://example.org",
                "location"     : "Türkiye",
                "email"        : "",
                "public_repos" : 0,
                "avatar_url"   : "https://avatars.invalid/org.png",
            }

        def sahte_gt(yontem, yol, govde=None, sure=60):
            cagrilar.append((yontem, yol, govde))
            if yontem == "GET" and yol == "/orgs/OrnekOrg":
                return 200, {
                    "full_name"   : "Yeni Ad",
                    "description" : "Eski bio",
                    "website"     : "",
                    "location"    : "",
                    "email"       : "",
                    "visibility"  : "private",
                }

            if yontem == "PATCH" and yol == "/orgs/OrnekOrg":
                return 200, {}

            if yontem == "POST" and yol == "/orgs/OrnekOrg/avatar":
                return 204, None

            raise AssertionError(f"beklenmeyen çağrı: {yontem} {yol}")

        with mock.patch.object(self.m, "gh", side_effect=sahte_gh), \
             mock.patch.object(self.m, "gt", side_effect=sahte_gt), \
             mock.patch.object(self.m, "avatar_indir", return_value=b"IMG"):
            sonuc = self.m.organizasyon_esitle("OrnekOrg", dene=False)

        self.assertEqual(sonuc, "profil")
        self.assertEqual(cagrilar[1][0], "PATCH")
        self.assertEqual(cagrilar[1][2]["description"], "Yeni bio")
        self.assertEqual(cagrilar[1][2]["website"], "https://example.org")
        self.assertEqual(cagrilar[2][1], "/orgs/OrnekOrg/avatar")

    def test_dene_kipi_degisiklik_yapmaz(self):
        cagrilar = []

        def sahte_gh(yol):
            return 200, {"name": "Yeni", "description": "Farklı", "blog": "example.org", "public_repos": 1, "avatar_url": "https://x/a.png"}

        def sahte_gt(yontem, yol, govde=None, sure=60):
            cagrilar.append((yontem, yol))
            return 200, {"full_name": "Eski", "description": "", "website": "", "location": "", "email": "", "visibility": "private"}

        with mock.patch.object(self.m, "gh", side_effect=sahte_gh), \
             mock.patch.object(self.m, "gt", side_effect=sahte_gt), \
             mock.patch.object(self.m, "avatar_indir", side_effect=AssertionError("dene kipinde indirilemez")):
            sonuc = self.m.organizasyon_esitle("OrnekOrg", dene=True)

        self.assertEqual(sonuc, "profil")
        self.assertEqual(cagrilar, [("GET", "/orgs/OrnekOrg")])

    def test_kullanici_profili_ve_avatari_esitlenir(self):
        cagrilar = []

        def sahte_gh(yol):
            return 200, {
                "name"       : "Ad Soyad",
                "bio"        : "Kısa bio",
                "blog"       : "example.tr",
                "location"   : "İstanbul",
                "avatar_url" : "https://avatars.invalid/u.png",
            }

        def sahte_gt(yontem, yol, govde=None, sure=60):
            cagrilar.append((yontem, yol, govde))
            if yontem == "GET" and yol == "/user/settings":
                return 200, {"full_name": "", "description": "", "website": "", "location": ""}

            if yontem == "PATCH" and yol == "/user/settings":
                return 200, {}

            if yontem == "POST" and yol == "/user/avatar":
                return 204, None

            raise AssertionError(f"beklenmeyen çağrı: {yontem} {yol}")

        with mock.patch.object(self.m, "gh", side_effect=sahte_gh), \
             mock.patch.object(self.m, "gt", side_effect=sahte_gt), \
             mock.patch.object(self.m, "avatar_indir", return_value=b"USERIMG"):
            sonuc = self.m.kullanici_esitle(dene=False)

        self.assertEqual(sonuc, "profil")
        self.assertEqual(cagrilar[1], ("PATCH", "/user/settings", {
            "full_name"   : "Ad Soyad",
            "description" : "Kısa bio",
            "website"     : "https://example.tr",
            "location"    : "İstanbul",
        }))
        self.assertEqual(cagrilar[2], ("POST", "/user/avatar", {
            "image" : base64.b64encode(b"USERIMG").decode(),
        }))

    def test_ayna_varsayilan_dali_esitlenir(self):
        cagrilar = []

        def sahte_gt(yontem, yol, govde=None, sure=60):
            cagrilar.append((yontem, yol, govde))
            if yontem == "GET" and yol == "/repos/ornek/deneme":
                return 200, {"mirror": True, "default_branch": "main"}

            if yontem == "POST" and yol == "/repos/ornek/deneme/mirror-sync":
                return 200, None

            if yontem == "PATCH" and yol == "/repos/ornek/deneme":
                return 200, {"default_branch": "master"}

            raise AssertionError(f"beklenmeyen çağrı: {yontem} {yol}")

        depo = {"owner" : {"login" : "ornek"}, "name" : "deneme", "default_branch" : "master"}
        with mock.patch.object(self.m, "gt", side_effect=sahte_gt), \
             mock.patch.object(self.m, "token_guncelle", return_value=False):
            sonuc, hata = self.m.isle(depo, dene=False)

        self.assertEqual((sonuc, hata), ("dal", ""))
        self.assertEqual(cagrilar[1], ("POST", "/repos/ornek/deneme/mirror-sync", None))
        self.assertEqual(cagrilar[2], ("PATCH", "/repos/ornek/deneme", {"default_branch": "master"}))

    def test_ayna_dali_dene_kipinde_degismez(self):
        cagrilar = []

        def sahte_gt(yontem, yol, govde=None, sure=60):
            cagrilar.append((yontem, yol))
            return 200, {"mirror": True, "default_branch": "main"}

        depo = {"owner" : {"login" : "ornek"}, "name" : "deneme", "default_branch" : "master"}
        with mock.patch.object(self.m, "gt", side_effect=sahte_gt), \
             mock.patch.object(self.m, "token_guncelle", return_value=False):
            sonuc, hata = self.m.isle(depo, dene=True)

        self.assertEqual((sonuc, hata), ("dal", ""))
        self.assertEqual(cagrilar, [("GET", "/repos/ornek/deneme")])


if __name__ == "__main__":
    unittest.main()
