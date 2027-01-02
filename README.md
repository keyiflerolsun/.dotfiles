# .dotfiles

Kabuk, masaüstü ve sunucu ayarlarım; her makinede aynı.

![Kekik masaüstü: Konsole, Dolphin, panel ve dock](.dots/.local/share/plasma/look-and-feel/Kekik/contents/previews/fullscreenpreview.jpg)

## Ne nerede

| Yer | Ne |
|---|---|
| `Sunucu.sh`, `CachyKDE.sh`, `WSL.sh`, `Termux.sh` | Sisteme göre ilk kurulum |
| `Kabuk.sh` | Yalnız zsh, tmux, Vim (kurulumlar da çağırır) |
| `KDE.sh` | Yalnız Kekik KDE: tema, yazı tipi, panel, kısayollar; yeniden koşunca kendi ayarın kalır (`make kde-diff` önce gösterir) |
| `Esitle.sh` | Kurulu sunucuları depoyla eşitler; burada ve sunucularda eklentileri ve uv'yi günceller |
| [`.dots/`](.dots/README.md) | Ev dizinine giden ayarlar, betiklerin ortak çıktı stili (`.local/lib/KekikStil.sh`) |
| [`for_proxmox/`](for_proxmox/README.md) | Proxmox rehberi ve node betikleri |
| `tests/` | Betik testleri |

## Ne yapmak istiyorsan

Depo bilgisayardaysa `make` yaz: komutlar listelenir. Sıfır makinede:

| Amaç | Komut |
|---|---|
| Sunucu kur (Ubuntu 24.04, Debian 13) | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Sunucu.sh \| bash` |
| WSL kur (Debian) | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/WSL.sh \| bash` |
| Termux kur (F-Droid) | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Termux.sh \| bash` |
| Herhangi bir KDE'ye Kekik temasını kur | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/KDE.sh \| bash` |
| Yalnız kabuk ayarlarını kur | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Kabuk.sh \| bash` |
| Kurulumdan sonra Tailscale'e gir | `sudo tailscale up --ssh` |
| İzlemeye ekle (Beszel) | Hub'daki "Sistem ekle" komutu |

## Diğer araçlar

| Yol | Ne |
|---|---|
| `for_nginx/nginx.conf` | Yerel uygulamaya reverse proxy örneği |
| `for_sstpc/sstpc.sh` | SSTP VPN: `sstpc.sh KULLANICI SIFRE DOMAIN` |
| `for_Brave/ublock.txt` | uBlock Origin ayar yedeği |
| `for_windows/*.reg` | Defender kapat/aç, "Terminalde aç" menüsü |
| `for_espanso/PKGBUILD` | Hazır derlenmiş Espanso'nun istediği eski wxWidgets kitaplıkları |
| [`for_zapret/`](for_zapret/README.md) | Zapret (DPI aşma): CachyOS ve Keenetic router |
| `pyCacheTemizleyici.sh` | Alt dizinlerdeki `__pycache__`'leri siler |
