#!/usr/bin/env bash
# Node yapılandırmasının tar.gz yedeği. Arşivde anahtar ve kabuk geçmişi var: yalnız root okur.
source "$(dirname "$(readlink -f "$0")")/lib.sh"
need_pve
lock backup
umask 077

BACKUP_DIR=/root/kekik_backups
BACKUP_FILE="${BACKUP_DIR}/kekik_config_backup_$(hostname)_$(date +%Y%m%d_%H%M%S).tar.gz"
CHECK_LIST=(
    /etc
    /root/.ssh /root/.zshrc /root/.zshrc.local /root/.bashrc /root/.bash_history /root/.zsh_history
    /usr/local/bin/*.sh
    /var/lib/tailscale
    /var/lib/vz/snippets
    /var/spool/cron/crontabs
)

banner "node yedeği" "$(hostname)"
echo

declare -a TARGETS=() MISSING=()
for item in "${CHECK_LIST[@]}"; do
    [[ -e $item ]] && TARGETS+=("$item") || MISSING+=("$item")
done
iyi eklendi "$(
    IFS=' '
    echo "${TARGETS[*]}"
) durum"
((${#MISSING[@]})) && uyari bulunamadı "$(
    IFS=' '
    echo "${MISSING[*]}"
)"

mkdir -p "$BACKUP_DIR"
ERR_FILE=$(mktemp)
STATE=$(mktemp -d)
trap 'rm -rf "$ERR_FILE" "$STATE"' EXIT

# /etc/pve'nin kaynağı config.db (canlı dosya, sqlite ile tutarlı kopya); ZFS özellikleri havuzun içinde durur
mkdir "$STATE/durum"
sqlite3 /var/lib/pve-cluster/config.db ".backup '$STATE/durum/config.db'" 2>> "$ERR_FILE"
zfs get -H -s local -o name,property,value all > "$STATE/durum/zfs-ozellikleri.txt" 2>> "$ERR_FILE"
zpool status -P > "$STATE/durum/zpool-status.txt" 2>> "$ERR_FILE"
apt-mark showmanual > "$STATE/durum/apt-manual.txt" 2>> "$ERR_FILE"
pveversion -v > "$STATE/durum/pveversion.txt" 2>> "$ERR_FILE"
lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,LABEL,MOUNTPOINT > "$STATE/durum/lsblk.txt" 2>> "$ERR_FILE"

tar -czf "$BACKUP_FILE" --warning=no-file-changed "${TARGETS[@]}" -C "$STATE" durum 2>> "$ERR_FILE" &
spin_wait $! arşiv "paketleniyor"
rc=$?

# tar 1: okurken değişen dosya, arşiv geçerli
if ((rc > 1)); then
    rm -f "$BACKUP_FILE"
    kotu arşiv "paketlenemedi (rc=$rc): $(tail -1 "$ERR_FILE")"
    echo

    exit 1
fi
iyi arşiv "$BACKUP_FILE"
iyi boyut "$(numfmt --to=iec "$(stat -c %s "$BACKUP_FILE")")"
echo
