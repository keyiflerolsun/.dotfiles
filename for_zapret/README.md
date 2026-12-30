# Zapret

Zapret, internet sağlayıcısının DPI ile yaptığı site engellerini paketleri bölerek aşar.

## Ne nerede

| Yer | Ne |
|---|---|
| `cachyos/` | CachyOS masaüstü: Makefile, kurulum, durum, ayar, Tailscale istisnası, DNS-over-TLS |
| `keenetic/config` | Keenetic router ayarı |

## Ne yapmak istiyorsan

| Amaç | Komut |
|---|---|
| CachyOS komutlarını gör | `cd cachyos && make` |
| CachyOS'a kur | `make setup` |
| Ayarı uygula | `make sync` |
| Çalışıyor mu, siteler açılıyor mu | `make status` |
| Strateji ara (engel değişince) | `make blockcheck` |
| Keenetic router'a kur | aşağıda [Keenetic](#keenetic) |

`make setup` sabit sürümü (`kur.sh` içinde `SURUM`) GitHub'dan indirir, sha256'yı doğrular, `/opt/zapret`'i baştan kurar ve `zapret.service`'i varsayılan kapalı bırakır (`disable --now`); ihtiyaç olunca `make start` ile açılır, `make sync` yalnız çalışıyorsa yeniden başlatır.
Sürüm yükseltmede `SURUM` ve `SHA256` birlikte değişir, ardından `make blockcheck`: ayardaki `NFQWS_OPT` bayrakları sürüme bağlı.

## Keenetic

Entware (OPKG) üstüne kurulur; ayar dosyası `keenetic/config`.

### Kurulum

1. [OPKG kurucusunu](http://bin.entware.net/mipssf-k3.4/installer/EN_mips-installer.tar.gz) router'ın belleğindeki `install`
   klasörüne koy. Telnet'le bağlanıp diski OPKG'ye ver:

   ```telnet
   opkg disk storage:/
   ```

2. SSH ile bağlan (kullanıcı `root`, parola `keenetic`) ve paketleri kur:

   ```sh
   opkg update
   opkg install coreutils-sort curl git-http grep gzip ipset iptables kmod_ndms nano xtables-addons_legacy
   ```

3. İnternet (WAN) arayüzünü öğren; kurulum sorar (DSL'de `ppp0`, Ethernet'te `eth2.2`): `ifconfig`.
4. [Zapret zip'ini](https://github.com/bol-van/zapret/releases/latest) router arayüzünden `/opt/tmp`'ye yükle ve kur:

   ```sh
   cd /opt/tmp && unzip zapret-master.zip && cd zapret-master && sh install_easy.sh
   cd ~ && rm -rf /opt/tmp/*
   ```

5. Açılışta başlasın. `/opt/zapret/init.d/sysv/zapret` içinde şu iki satır bulunmalı:
   `PATH=/opt/sbin:/opt/bin:/opt/usr/sbin:/opt/usr/bin:/usr/sbin:/usr/bin:/sbin:/bin` ve `WS_USER=nobody`.

   ```sh
   ln -fs /opt/zapret/init.d/sysv/zapret /opt/etc/init.d/S90-zapret
   ```

6. Router güvenlik duvarını yeniledikçe zapret kurallarını geri koyan betik:

   ```sh
   cat > /opt/etc/ndm/netfilter.d/000-zapret.sh <<'EOF'
   #!/bin/sh
   [ "$type" == "ip6tables" ] && exit 0
   [ "$table" != "mangle" ] && exit 0
   /opt/zapret/init.d/sysv/zapret restart-fw
   EOF
   chmod +x /opt/etc/ndm/netfilter.d/000-zapret.sh
   iptables-save
   /opt/zapret/init.d/sysv/zapret start
   ```

### Ayar

Ayar dosyasının tamamı bu depoda `keenetic/config`. Router'da `/opt/zapret/config` yerine konur, sonra servis yeniden
başlatılır: `/opt/zapret/init.d/sysv/zapret restart`.

### OPKG'yi kaldırma

Telnet'le bağlan:

```telnet
no opkg disk
no system mount storage:
erase storage:
```
