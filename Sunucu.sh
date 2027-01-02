#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Ubuntu / Debian Kurulum Paketi (Ubuntu 24.04, Debian 13)

# Yüklemek İçin: `curl https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Sunucu.sh | bash`

set -euo pipefail
. /etc/os-release # ID: ubuntu | debian

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# * Soru penceresi günlüğe düşüp kurulumu bekletmesin: paket soruları varsayılanla geçilir, elle değişen ayar dosyası korunur
apt_() { sudo env DEBIAN_FRONTEND=noninteractive apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@"; }

# ? Sunucu Güncellemesi (tamamen sessiz)
guncelleme() {
    # * needrestart prompt'unu kapat
    if [[ -f /etc/needrestart/needrestart.conf ]]; then
        sudo sed -i "s/#\$nrconf{restart} = 'i';/\$nrconf{restart} = 'a';/" /etc/needrestart/needrestart.conf || true
    fi

    apt_ update
    apt_ upgrade
    apt_ dist-upgrade
}

# ? Locale & TZ (non-interactive)
dil_ve_saat() {
    apt_ install locales
    [[ $ID == ubuntu ]] && apt_ install language-pack-tr-base
    sudo sed -i -e 's/^# *tr_TR.UTF-8 UTF-8/tr_TR.UTF-8 UTF-8/' /etc/locale.gen
    sudo locale-gen tr_TR.UTF-8
    sudo update-locale LANG=tr_TR.UTF-8
    sudo timedatectl set-timezone Europe/Istanbul
}

# sudo apt install avahi-daemon -y && sudo systemctl enable avahi-daemon && sudo systemctl start avahi-daemon

# ? Paketler
paketler() {
    # * Temel: ağ, git, kabuk, dosya yöneticisi
    paket_kur apt_ install -- wget curl git zsh htop mc
    # * Kabuk araçları (Ubuntu'da bat'ın adı batcat; .zshrc ikisini de tanır)
    paket_kur apt_ install -- jq ffmpeg fzf fd-find zoxide bat git-delta tmux tmuxinator
    # * fastfetch Ubuntu 24.04 deposunda yok, oradaki sunucularda bu PPA'dan; Debian 13 deposunda var
    if [[ $ID == ubuntu ]]; then
        apt_ install software-properties-common
        sudo add-apt-repository -y ppa:zhangsongcui3371/fastfetch || uyar "fastfetch PPA'sı eklenemedi"
    fi
    paket_kur apt_ install -- fastfetch
    # * Editörler (xclip/xsel: micro'nun pano desteği; clangd: vim'de C dil sunucusu)
    paket_kur apt_ install -- vim ripgrep clangd micro xclip xsel
    # * Python (venv: vim dil sunucusu kurulumu için)
    paket_kur apt_ install -- python3-dev python3-venv
    # * Ruby ve derleyici (colorls için)
    paket_kur apt_ install -- ruby ruby-dev build-essential

    # * fd: Debian/Ubuntu'daki fdfind adını fd olarak bağla
    mkdir -p ~/.local/bin && ln -sf /usr/bin/fdfind ~/.local/bin/fd
}

# echo "KekikAkademi" > /etc/hostname
# ulimit -n 4096

# ? Tailscale (oturum açma etkileşimli: betik bitince `sudo tailscale up --ssh`)
tailscale_kur() {
    curl -fsSL https://tailscale.com/install.sh | sh
}

# ? Beszel ajanı: anahtar ve token hub'a özgü, repoya yazılmaz
# * Hub'da "Sistem ekle" komutunu kopyalayıp çalıştırın (curl -sL https://get.beszel.dev -o /tmp/install-agent.sh …)

# ? uv (pip kullanılmıyor; yt/mp3 alias'ları uvx ile çalışır)
uv_ve_colorls() {
    curl -LsSf https://astral.sh/uv/install.sh | sh
    # ~/.local/bin/uv tool install nvitop
    # ~/.local/bin/uv tool install bpython

    # * Ruby: colorls
    sudo gem install --no-document colorls || uyar "kurulamadı: colorls"
}

# ? Kabuk ortamı: Oh My Zsh, zsh/tmux/Vim dotfile'ları, Vim eklentileri, git (ortak betik)
kabuk_ortami() {
    curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Kabuk.sh | bash

    # * Makineye özgü kabuk ayarı .zshrc.local'a (ortak .zshrc her cihazda aynı kalır)
    grep -qs 'ulimit -n' ~/.zshrc.local || printf '\n# ! "too many open files" hatası için\nulimit -n 32768\n' >> ~/.zshrc.local

    # * Varsayılan kabuk zsh
    sudo chsh -s "$(which zsh)" "$(id -un)"
}

# ? Swap Alanı Oluştur (4GB)
# sudo fallocate -l 4G /swap
# sudo chmod 600 /swap
# sudo chown root:root /swap
# sudo mkswap /swap
# sudo swapon /swap
# echo '/swap swap swap defaults 0 0' | sudo tee -a /etc/fstab
# free

# ? Docker Son Sürüm » https://docs.docker.com/engine/install/ (depo adresi dağıtıma göre: linux/ubuntu ya da linux/debian)
docker_kur() {
    apt_ install ca-certificates curl
    sudo mkdir -p -m 0755 /etc/apt/keyrings
    # * .asc doğrudan kullanılır (gpg --dearmor ikinci koşuda "dosya var" diye durur)
    sudo curl -fsSL https://download.docker.com/linux/"$ID"/gpg -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
    apt_ update
    apt_ install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    sudo systemctl enable docker.service
    sudo systemctl start docker.service

    # SUDO ile çalıştırılıyorsa gerçek kullanıcıyı gruba ekle
    DOCKER_USER="${SUDO_USER:-${USER:-root}}" # set -u: cloud-init/curl|bash koşusunda USER boş olabilir
    sudo usermod -aG docker "$DOCKER_USER" || true

    # * Derleme önbelleği en çok 3 GB ve diskte 3 GB boş kalır (yüzde yazılırsa Docker açılmaz, --validate yakalamaz): Docker'ın kendi sınırı diskin dörtte üçü, 42 GB'lık diskte 18 GB birikmişti
    ## * Docker IPv6 -- https://medium.com/@skleeschulte/how-to-enable-ipv6-for-docker-containers-on-ubuntu-18-04-c68394a219a2
    sudo tee /etc/docker/daemon.json > /dev/null << EOF
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "2" },
  "ipv6": true,
  "fixed-cidr-v6": "fd00:dead:beef::/48",
  "ip6tables": true,
  "default-address-pools": [
    { "base": "172.20.0.0/14", "size": 24 },
    { "base": "fd00:dead:beef::/48", "size": 64 }
  ],
  "builder": { "gc": { "enabled": true, "defaultReservedSpace": "1GB", "defaultMaxUsedSpace": "3GB", "defaultMinFreeSpace": "3GB" } }
}
EOF

    # * nftables.service her nftables paket güncellemesinde yeniden başlar ve /etc/nftables.conf'un "flush ruleset" satırı Docker'ın NAT
    #   ve FORWARD kurallarını siler; Docker onları yalnız başlarken yazdığı için Docker servislerinin internet çıkışı kesilir. Servis kural
    #   taşımıyor (boş zincirler): kapatılır, durdurma da kuralları sildiği için Docker hemen ardından yeniden başlar
    sudo systemctl disable --now nftables 2> /dev/null || true
    sudo systemctl restart docker
}

# sudo ip6tables -t nat -A POSTROUTING -s fd00::/80 ! -o docker0 -j MASQUERADE
# apt_ install iptables-persistent
# sudo iptables-save > /etc/iptables/rules.v4
# sudo ip6tables-save > /etc/iptables/rules.v6
# sudo ufw allow tcp
# sudo ufw disable

## * https://github.com/keyiflerolsun/docker-compose_Yenir_Mi
# docker run -d --name=portainer --restart=always -p 8000:8000 -p 9000:9000 -v /var/run/docker.sock:/var/run/docker.sock -v portainer_data:/data portainer/portainer-ce:latest
# docker run -d --name mongodb --restart unless-stopped -p 27017:27017 -e MONGO_INITDB_ROOT_USERNAME=keyiflerolsun -e MONGO_INITDB_ROOT_PASSWORD=sifre mongo:latest --auth
# docker run -d --name=nginx-proxy-manager --restart=unless-stopped -p 80:80 -p 81:81 -p 443:443 -v /root/nginx-proxy-manager/data:/data -v /root/nginx-proxy-manager/letsencrypt:/etc/letsencrypt jc21/nginx-proxy-manager:latest

# ? too many open files hatası çözümü
sinirlar() {
    # * Ayrı .d dosyaları: betik yeniden koşunca satırlar çoğalmaz; "*" root'u kapsamaz, root ayrıca yazılır
    sudo tee /etc/security/limits.d/90-nofile.conf > /dev/null << EOF
root      soft    nofile  100000
root      hard    nofile  100000
*         soft    nofile  100000
*         hard    nofile  100000
EOF

    # * fs.* ve vm.* CT'de (LXC) isim alanlı değil, host'un değeri geçerli: yalnız VM ve fiziksel makinede yazılır
    if ! systemd-detect-virt -cq; then
        sudo tee /etc/sysctl.d/90-kekik.conf > /dev/null << EOF
# ! "too many open files" hatası için
fs.file-max = 2097152

# ! RAM dolmadan takasa geçmesin (sunucuların çoğunda elle verilmişti)
vm.swappiness = 10
EOF
    fi

    grep -q pam_limits /etc/pam.d/common-session || echo "session required pam_limits.so" | sudo tee -a /etc/pam.d/common-session > /dev/null
    sudo sysctl --system > /dev/null || true
}

# ---------- unattended-upgrades helpers ----------
set_unattended_option() {
    local file="$1" key="$2" value="$3"
    sudo touch "$file"
    if sudo grep -qE "^[[:space:]]*(//[[:space:]]*)?${key}[[:space:]]+" "$file"; then
        sudo sed -i -E "s|^[[:space:]]*(//[[:space:]]*)?${key}[[:space:]]+.*|${key} \"${value}\";|g" "$file"
    else
        echo "${key} \"${value}\";" | sudo tee -a "$file" > /dev/null
    fi
}

# Bu anahtarların dosyada yorumlu/yorumsuz TÜM tekrarlarını temizler
purge_unattended_keys() {
    local file="$1"
    sudo sed -i -E '
    /^[[:space:]]*\/\/[[:space:]]*Unattended-Upgrade::(Remove-Unused-Kernel-Packages|Remove-New-Unused-Dependencies|Remove-Unused-Dependencies|Automatic-Reboot|Automatic-Reboot-WithUsers|Automatic-Reboot-Time|SyslogEnable|DevRelease)\b/d
    /^[[:space:]]*Unattended-Upgrade::(Remove-Unused-Kernel-Packages|Remove-New-Unused-Dependencies|Remove-Unused-Dependencies|Automatic-Reboot|Automatic-Reboot-WithUsers|Automatic-Reboot-Time|SyslogEnable|DevRelease)\b/d
    /^[[:space:]]*\/\/[[:space:]]*when[[:space:]]+Unattended-Upgrade::Automatic-Reboot\b/d
  ' "$file"
}

# ? Güvenlik: unattended-upgrades (Otomatik Güvenlik Güncellemeleri)
otomatik_guncelleme() {
    apt_ install unattended-upgrades apt-listchanges
    [[ $ID == ubuntu ]] && apt_ install update-notifier-common

    UNATTENDED_CONF="/etc/apt/apt.conf.d/50unattended-upgrades"
    if [[ ! -f "$UNATTENDED_CONF" ]]; then
        sudo cp /usr/share/unattended-upgrades/50unattended-upgrades "$UNATTENDED_CONF"
    fi

    # Önce ilgili anahtarları tamamen temizle (tekrarları engeller)
    purge_unattended_keys "$UNATTENDED_CONF"

    # Kullanılmayan kernel/bağımlılıkları kaldır
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::Remove-Unused-Kernel-Packages" "true"
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::Remove-New-Unused-Dependencies" "true"
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::Remove-Unused-Dependencies" "true"

    # Otomatik reboot KAPALI (prod safe)
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::Automatic-Reboot" "false"
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::Automatic-Reboot-WithUsers" "false"

    # Loglama
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::SyslogEnable" "true"

    # Geliştirme sürümlerini yoksay
    set_unattended_option "$UNATTENDED_CONF" "Unattended-Upgrade::DevRelease" "false"

    # security origin satırını yorumdan çıkar
    sudo sed -i -E 's|^[[:space:]]*//[[:space:]]*("\$\{distro_id\}:\$\{distro_codename\}-security";)|\1|' "$UNATTENDED_CONF"

    # 20auto-upgrades her çalıştırmada aynı içerik
    sudo tee /etc/apt/apt.conf.d/20auto-upgrades > /dev/null << 'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::AutocleanInterval "7";
EOF

    # unattended-upgrades servisini etkinleştir
    sudo systemctl enable unattended-upgrades
    sudo systemctl restart unattended-upgrades
}

# ? Güvenlik: Fail2Ban
fail2ban_kur() {
    apt_ install fail2ban

    sudo tee /etc/fail2ban/jail.local > /dev/null << EOF
[DEFAULT]
# IP adresinizi buraya ekleyerek kendinizi engellenmekten koruyun
# ignoreip = 127.0.0.1/8 ::1

bantime  = 1h
findtime = 10m
maxretry = 3

banaction = nftables-multiport
backend = auto

[sshd]
enabled = true
port    = ssh
logpath = %(sshd_log)s
backend = %(sshd_backend)s
maxretry = 3

[recidive]
enabled   = true
logpath   = /var/log/fail2ban.log
banaction = nftables-allports
bantime   = 1w
findtime  = 1d
maxretry  = 5

[scripts]
enabled = true
filter = sshd
port = 1,2,3,4,5,6,7,8,9,10
EOF

    # * Debian 13'te auth.log yok (sshd yalnız journal'a yazar): sshd jail'leri journal'dan okur, recidive kendi dosyasından
    if [[ $ID == debian ]]; then
        apt_ install python3-systemd
        sudo tee /etc/fail2ban/jail.d/zz-debian.local > /dev/null << EOF
[DEFAULT]
backend = systemd

[recidive]
backend = auto
EOF
    fi

    # Fail2Ban servisini etkinleştir
    sudo systemctl enable fail2ban
    sudo systemctl restart fail2ban
}

# ? Son Kontroller (sonuçları günlükte)
son_kontroller() {
    sudo unattended-upgrades --dry-run --debug | tail -n 20 || true
    sudo fail2ban-client status || true
    sudo fail2ban-client status sshd || true
}

# ? Yeniden başlatma gerekiyor mu: paketler istedi ya da kurulu en yeni kernel çalışan değil (CT'de kernel kurulu olmaz)
yeniden_baslatma() {
    local yeni
    yeni=$(find /boot -maxdepth 1 -name 'vmlinuz-*' | sort -V | tail -n 1)
    if [[ -f /run/reboot-required || (-n $yeni && ${yeni#/boot/vmlinuz-} != "$(uname -r)") ]]; then
        uyari "yeniden başlat" "gerekiyor: sudo reboot"
    else
        iyi "yeniden başlat" "gerekmiyor; zsh ve docker grubu yeni oturumda gelir"
    fi
}

kurulum "kekik sunucu" "$PRETTY_NAME" 11
sudo_ac
adim "Sistem güncellemesi" guncelleme
adim "Dil ve saat dilimi" dil_ve_saat
adim "Paketler" paketler
adim "Tailscale" tailscale_kur
adim "uv ve colorls" uv_ve_colorls
adim "Kabuk ortamı" kabuk_ortami
adim "Docker" docker_kur
adim "Dosya ve bellek sınırları" sinirlar
adim "Otomatik güncelleme" otomatik_guncelleme
adim "Fail2Ban" fail2ban_kur
adim "Son kontroller" son_kontroller
bitti
bilgi tailscale "sudo tailscale up --ssh"
yeniden_baslatma
