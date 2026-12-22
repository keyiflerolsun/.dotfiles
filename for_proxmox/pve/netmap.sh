#!/usr/bin/env bash
# Ağ kartları, IP blokları ve yönlendirme tablosu. Salt okunur.
source "$(dirname "$(readlink -f "$0")")/lib.sh"

banner "ağ haritası" "$(hostname)"

# ? Fiziksel ağ kartları
bolum "FİZİKSEL AĞ KARTLARI"
tablo "PORT:10" "DURUM:7" "MTU:5" "HIZ:7" "MAC ADRESİ / KÖPRÜ:30"
for path in /sys/class/net/*; do
    [[ -L $path/device ]] || continue # yalnız fiziksel kart
    dev=${path##*/}
    state=$(< "$path/operstate")
    mtu=$(< "$path/mtu")
    mac=$(< "$path/address")
    speed=$(cat "$path/speed" 2> /dev/null)
    master=$(readlink "$path/master")
    master=${master##*/}

    info=$mac
    [[ -n $master ]] && info+=" → $master"
    [[ $state == up ]] && renk=$YESIL || renk=$SOLUK
    [[ $speed =~ ^[1-9][0-9]*$ ]] && speed+=M || speed='---'
    satir "$MAVI" "$dev" "$renk" "${state^^}" '' "$mtu" "$SARI" "$speed" '' "$info"
done

# ? Aktif IP adresleri ve köprüler
bolum "IP BLOKLARI VE SANAL AĞLAR"
tablo "ARAYÜZ:12" "TİP:9" "MTU:5" "IP ADRESİ:26"
while read -r _ dev _ ip_cidr _; do
    [[ $dev == lo ]] && continue
    case $dev in
        *veth*)
            type='LXC/Veth'
            renk=$SOLUK
            ;;
        *tailscale* | *wg* | *tun*)
            type='VPN'
            renk=$MAVI
            ;;
        *bond*)
            type='Bond'
            renk=$YESIL
            ;;
        *br*)
            type='Bridge'
            renk=$MOR
            ;;
        *)
            type='Standart'
            renk=$YESIL
            ;;
    esac
    mtu=$(cat "/sys/class/net/$dev/mtu" 2> /dev/null || echo ---)
    satir "$SARI" "$dev" "$renk" "$type" '' "$mtu" "$MAVI" "$ip_cidr"
done < <(ip -o -4 addr show)

# ? Yönlendirme tablosu
bolum "YÖNLENDİRME TABLOSU"
tablo "HEDEF AĞ:18" "GATEWAY:18" "ARAYÜZ:12"
while read -r line; do
    dest=${line%% *}
    gw=$(grep -oP 'via \K\S+' <<< "$line") || gw='doğrudan (yerel)'
    dev=$(grep -oP 'dev \K\S+' <<< "$line")
    renk=''
    [[ $dest == default ]] && {
        dest='0.0.0.0/0 (INT)'
        renk=$YESIL
    }
    satir "$renk" "$dest" "$SARI" "$gw" "$MAVI" "$dev"
done < <(ip -4 route)
echo
