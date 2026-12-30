# Proxmox VE kurulum sonrası

Temiz bir Proxmox kurulumundan sonra node'u ayarlama adımları ve node ile CT betikleri. Her betiğin ayrıntısı kendi başındaki
yorumda.

## Ne nerede

| Yer | Ne |
|---|---|
| `pve/` | Node yönetim betikleri: rapor, yedek, güncelleme, disk kotası |
| `host/` | Node'a kurulan izleyiciler: `smart-iz`, `kesinti-izle`, `esitlik-iz`; disk büyütme zamanlayıcısı `ct-buyut` |
| `router/` | Elektrik dönünce node'ları uyandıran router betiği |
| `for_lxcs/` | CT'lerde kullanılan araçlar: Dockhand ajanı, Gitea mirror'ı, Immich panosu (kurulumu betiğin başında), Docker ve AdGuard raporu, Mongo güncellemesi; `systemd/` açılış sırası ekleri (Docker Tailscale DNS'ini, logrotate fail2ban'ı bekler) |
| `mail/` | Posta sunucusu (Stalwart, Bulwark) compose'u, aktarıcının HAProxy ve CapRover dosyaları |
| `tools/` | Bozuk karakter taraması (`karakter_tara.py`) |

## Ne yapmak istiyorsan

| Amaç | Nerede |
|---|---|
| Yeni node'u ayarla | Sırayla: Temel araçlar, Depolama ve bellek, Kabuk, Telegram bildirimleri |
| Betikleri ve dotfile'ları node'lara dağıt | Depo kökünden `./Esitle.sh -y <node>...` |
| Node raporu al | `/root/pve/vitals.sh` |
| Docker'lı makineyi Dockhand'e bağla | "Dockhand ajanı" |
| GitHub depolarını Gitea'ya mirror'la | "GitHub → Gitea mirror'ı" |
| Posta sunucusunu kur | `mail/`'de `chown 2000:2000 etc data && docker compose up -d`, sonra web sihirbazı |
| Sunucuda bozuk karakter ara | `ssh root@<node> 'python3 -I -' < tools/karakter_tara.py` |

## 1. Temel araçlar

Topluluk betikleriyle güncelleme, mikrokod, güç ayarı ve CT'ler için otomatik güncelleme takvimi.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/tools/pve/post-pve-install.sh)"
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/tools/pve/microcode.sh)"
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/tools/pve/scaling-governor.sh)"
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/tools/pve/cron-update-lxcs.sh)"
```

## 2. Depolama ve bellek

ZFS önbelleği RAM'in ~%10'uyla sınırlanır (sınırsızken CT'lerin belleğiyle yarışır). Günlük 500M, yedek bandı 50 MiB/sn ile
sınırlanır. Takası olmayan node'a zram kurulur; `vm.swappiness` varsayılan kalır.

```bash
zfs set compression=lz4 rpool && zfs set atime=off rpool && zfs set xattr=sa rpool && zpool upgrade -a
echo "options zfs zfs_arc_max=$(( $(awk '/MemTotal/ {print $2}' /proc/meminfo) * 1024 / 10 ))" > /etc/modprobe.d/zfs.conf
update-initramfs -u -k all
mkdir -p /etc/systemd/journald.conf.d && printf '[Journal]\nSystemMaxUse=500M\n' > /etc/systemd/journald.conf.d/sinir.conf
systemctl restart systemd-journald
proxmox-backup-manager node update --task-log-max-days 90 --default-lang tr   # yalnız PBS kurulu node'da
grep -q '^bwlimit:' /etc/vzdump.conf || echo 'bwlimit: 51200' >> /etc/vzdump.conf
apt install -y systemd-zram-generator   # yalnız takası olmayan node'da, sonraki iki satırla
printf '[zram0]\nzram-size = 4096\ncompression-algorithm = zstd\nswap-priority = 100\n' > /etc/systemd/zram-generator.conf
systemctl daemon-reload && systemctl start dev-zram0.swap
```

ZFS yerine ext4 (LVM) kurulduysa `local-lvm` kaldırılıp köke eklenir:
`lvremove /dev/pve/data -y && lvextend -l +100%FREE /dev/pve/root && resize2fs /dev/mapper/pve-root`.

## 3. Kabuk

Node'a `Sunucu.sh` koşulmaz (Docker, fail2ban ve yeniden başlatma içerir). Yalnız paketler ve ortak kabuk betiği kurulur; sonraki
güncellemeleri `Esitle.sh` yazar.

```bash
apt install -y zsh git curl vim tmux fzf fd-find zoxide bat ripgrep jq fastfetch micro clangd python3-venv ruby-dev build-essential iperf3
curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Kabuk.sh | bash
mkdir -p ~/.local/bin && ln -sf /usr/bin/fdfind ~/.local/bin/fd && gem install --no-document colorls && chsh -s "$(which zsh)"
curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/for_proxmox/host/zshenv -o /root/.zshenv   # Tailscale SSH'ta boş kalan LANG
```

## 4. Telegram bildirimleri

`Datacenter > Notifications > ADD > WebHook`: URL `https://api.telegram.org/bot{{ secrets.bot_token }}/sendMessage`, `POST`,
başlık `Content-Type: application/json`. Mesaj sınırına takılmamak için `/usr/share/pve-manager/templates/default/vzdump-body.txt.hbs`
boşaltılır ([forum](https://forum.proxmox.com/threads/telegram-webhook-notifications.161217/#post-749388)). PBS gövdesinde 🔔 yerine ✅, 🏠 yerine 🖥:

```json
{
  "chat_id": "{{ secrets.chat_id }}",
  "text": "<b>{{#if (eq severity 'info')}}ℹ️{{else if (eq severity 'notice')}}🔔{{else if (eq severity 'warning')}}⚠️{{else if (eq severity 'error')}}🚨{{else}}❓{{/if}} [{{severity}}] {{title}}</b>\n\n🏠 <b>:</b> <code>{{fields.hostname}}</code>\n🛠 <b>:</b> <code>{{fields.type}}</code>\n\n<pre>{{message}}</pre>",
  "parse_mode": "HTML",
  "disable_web_page_preview": true
}
```

## 5. Node betikleri

`Esitle.sh` node'da `/root/pve/`, `host/` betiklerini ve birimlerini, kabuk dotfile'larını, çalışan CT'lerin dotfile'larını ve
`for_lxcs/systemd/` eklerini eşitler; `-y` olmadan yalnız farkı gösterir. Ad çözümünde kullanılmayan `systemd-resolved`'u CT'lerde
kapatır (geri dönüş: `systemctl enable --now systemd-resolved`). Değişiklik yapan betikler aynı anda tek kopya çalışır.

| Betik | Ne yapar | Değiştirir mi |
|---|---|---|
| `pve/vitals.sh` | Disk ömrü, depolama, ZFS havuzları, CT/VM kotaları | Hayır |
| `pve/netmap.sh` | Ağ kartları, IP blokları, yönlendirme | Hayır |
| `pve/tasks.sh` | PBS ad alanları, yedek işleri, GC/prune, son görevler | Hayır |
| `pve/resizer.sh` | CT kök disk kotasını %65 doluluğa göre önerir | Onayla |
| `host/ct-buyut.timer` | Yarım saatte bir `resizer.sh --buyut`: %75'i geçen CT'nin kotasını sormadan büyütür, küçültmez | Evet |
| `pve/backup.sh` | Node ayarlarının ve durumunun arşivi (`/root/kekik_backups/`) | Evet |
| `pve/updater.sh` | Node'ları ve çalışan CT'leri sırayla günceller | Onayla |
| `pve/cloudflared_updater.sh` | `cloudflared` Docker servisini yeni imajla kurar, düşerse eskisine döner (`-y` onaysız) | Onayla |
| `pve/template_updater.sh` | Node'daki LXC ve VM şablonlarını geçici klonda güncelleyip geri paketler (`-y`, `--yedek <depo>`) | Onayla |
| `host/smart-iz` | Günde bir NVMe aşınma satırı | Hayır |
| `host/kesinti-izle` | Elektrik kesintisi sürerse node'u kapatır (`--kuru` kapatmadan karar verir) | Evet |
| `host/esitlik-iz` | Başarısız birim, bekleyen güncelleme ve yapılandırma özetini saatte bir journal'a yazar | Hayır |
| `router/kesinti-uyandir` | Elektrik dönünce kapalı node'ları Wake-on-LAN ile uyandırır | Evet |

## 6. Dockhand ajanı (`for_lxcs/hawser.sh`)

Docker'lı makineyi Dockhand'e bağlar: ajan token ister, yalnız Tailscale'den erişilir. Token komut satırına yazılmaz.

Önce token'ı üret ve Dockhand'de ortamı eklerken aynı değeri gir (bağlantı `hawser-standard`, port `2376`); sonra kur:

```bash
(umask 077; openssl rand -hex 32 > ~/.hawser_token)
sudo env HAWSER_TOKEN="$(cat ~/.hawser_token)" bash for_proxmox/for_lxcs/hawser.sh && rm ~/.hawser_token
```

## 7. GitHub → Gitea mirror'ı (`for_lxcs/hub2tea.py`)

GitHub'daki depolar Gitea'da pull mirror olarak durur; betik günde bir yeni depoyu ekler ve mirror'ların token'ını eşitler.
`GITEA_FIRST_REPOS` ile belirtilen depolar Gitea-first olarak tutulur: GitHub'a tek yönlü push mirror kurulur, pull mirror yapılmaz.
Ayar `/root/hub2tea.env` (600); anahtarlar betiğin başında.

```bash
cd for_proxmox/for_lxcs
install -m 755 hub2tea.py /usr/local/sbin/hub2tea && install -m 644 hub2tea.service hub2tea.timer /etc/systemd/system/
systemctl daemon-reload && systemctl enable --now hub2tea.timer
set -a; . /root/hub2tea.env; set +a; hub2tea --dene   # değişiklik yapmadan plan
```
