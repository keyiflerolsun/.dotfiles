# .dotfiles

Kabuk, masaüstü ve sunucu ayarlarım; her makinede aynı.

## Ne nerede

| Yer | Ne |
|---|---|
| `Sunucu.sh`, `CachyKDE.sh`, `WSL.sh`, `Termux.sh` | Sisteme göre ilk kurulum |
| `Kabuk.sh` | Yalnız zsh, tmux, Vim (kurulumlar da çağırır) |
| `KDE.sh` | Yalnız Kekik KDE: tema, yazı tipi, panel, kısayollar |
| `Esitle.sh` | Kurulu sunucuları depoyla eşitler |
| [`.dots/`](.dots/README.md) | Ev dizinine giden ayarlar, betiklerin ortak çıktı stili (`.local/lib/stil.sh`) |
| [`for_proxmox/`](for_proxmox/README.md) | Proxmox rehberi ve node betikleri |
| `testler/` | Betik testleri |

## Ne yapmak istiyorsan

| Amaç | Komut |
|---|---|
| Sunucu kur (Ubuntu 24.04, Debian 13) | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/Sunucu.sh \| bash` |
| Masaüstü kur (CachyOS KDE) | `bash CachyKDE.sh` |
| WSL kur (Debian) | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/WSL.sh \| bash` |
| Termux kur (F-Droid) | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/Termux.sh \| bash` |
| Herhangi bir KDE'ye Kekik temasını kur | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/KDE.sh \| bash` |
| Yalnız kabuk ayarlarını kur | `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/main/Kabuk.sh \| bash` |
| Sunucuyla farkı gör (`-y` uygular) | `./Esitle.sh <sunucu>` |
| Kurulumdan sonra Tailscale'e gir | `sudo tailscale up --ssh` |
| İzlemeye ekle (Beszel) | Hub'daki "Sistem ekle" komutu |

## Diğer araçlar

| Yol | Ne |
|---|---|
| `for_nginx/nginx.conf` | Yerel uygulamaya reverse proxy örneği |
| `for_sstpc/sstpc.sh` | SSTP VPN: `sstpc.sh KULLANICI SIFRE DOMAIN` |
| `for_Brave/ublock.txt` | uBlock Origin ayar yedeği |
| `for_windows/*.reg` | Defender kapat/aç, "Terminalde aç" menüsü |
| [`for_zapret/`](for_zapret/README.md) | Zapret (DPI aşma): CachyOS ve Keenetic router |
| `ping.sh` | Servis ve oyun sunucularına gecikme tablosu |
| `pyCacheTemizleyici.sh` | Alt dizinlerdeki `__pycache__`'leri siler |
| `scrcpy_baslat.sh` | Telefonu kablosuz adb ile scrcpy'de açar |
