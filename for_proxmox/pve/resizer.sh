#!/usr/bin/env bash
# LXC kök disk kotasını %65 doluluğa göre önerir, onayla uygular.
# pve küçültmeyi desteklemez: küçültme yalnız ZFS'te refquota ve conf ile.
source "$(dirname "$(readlink -f "$0")")/lib.sh"
need_pve
lock resizer

TARGET_PCT=65
MIN_GB=2
GIB=1073741824

banner "ct boyutlandırma" "hedef doluluk %${TARGET_PCT}"
echo
tablo "ID:4" "CT ADI:16" "KULLANIM:8" "DEĞİŞİM:14" "DURUM:9"

declare -a PLAN=()
while read -r vmid status _lock name; do
    [[ -n $name ]] || name=$_lock # Lock sütunu boşsa ad üçüncü alandır
    ct_disk "$vmid" "$status"
    [[ -n $CT_STORE ]] && ((CT_USED > 0 && CT_QUOTA > 0)) || continue

    target_gb=$(((CT_USED * 100 / TARGET_PCT + GIB - 1) / GIB))
    ((target_gb < MIN_GB)) && target_gb=$MIN_GB
    new="${target_gb}G"
    new_b=$((target_gb * GIB))

    renk=$SOLUK
    if [[ -n $CT_TEMPLATE ]]; then
        state=şablon
    elif [[ -n $CT_LOCK ]]; then
        state=kilitli
    elif ((new_b > CT_QUOTA)); then
        state=büyüyecek
        renk=$SARI
        PLAN+=("grow|$vmid|$CT_SIZE|$new|")
    elif ((new_b < CT_QUOTA)) && [[ -n $CT_DS ]]; then
        state=küçülecek
        renk=$MAVI
        PLAN+=("shrink|$vmid|$CT_SIZE|$new|$CT_DS")
    elif ((new_b < CT_QUOTA)); then
        state=elle
    else
        state=ideal
        renk=$YESIL
    fi
    satir '' "$vmid" '' "$name" "$MOR" "$(awk -v b="$CT_USED" 'BEGIN {printf "%.2fG", b / 1073741824}')" "$renk" "$CT_SIZE → $new" "$renk" "$state"
done < <(pct list | tail -n +2)

if ((${#PLAN[@]} == 0)); then
    echo
    iyi tamam "bütün CT'ler ideal boyutta, değişiklik yok"
    echo
    exit 0
fi

if ! confirm 'Değişiklikler uygulansın mı?'; then
    echo
    sonuk iptal "hiçbir değişiklik yapılmadı"
    echo
    exit 0
fi

bolum "UYGULANIYOR"
FAILED=0
for item in "${PLAN[@]}"; do
    IFS='|' read -r action vmid old new ds <<< "$item"
    conf=$(guest_conf lxc "$vmid")
    # onay beklerken conf değiştiyse plan bayattır
    if grep -q '^lock:' <<< "$conf" || ! grep -Eq "^rootfs: .*size=${old}(,|$)" <<< "$conf"; then
        uyari "CT $vmid" "yapılandırma değişti ya da kilitli, atlandı"
        FAILED=$((FAILED + 1)); continue
    fi
    if [[ $action == grow ]]; then
        out=$(pct resize "$vmid" rootfs "$new" 2>&1)
        rc=$?
    else
        # yalnız ana bölümün rootfs satırı; snapshot ve mp satırları değişmez
        out=$(zfs set "refquota=$new" "$ds" 2>&1 \
            && sed -i "1,/^\[/{/^rootfs:/s/size=${old}\(,\|$\)/size=${new}\1/}" "/etc/pve/lxc/${vmid}.conf" 2>&1)
        rc=$?
    fi
    if ((rc == 0)); then
        iyi "CT $vmid" "kota $old → $new"
    else
        FAILED=$((FAILED + 1))
        kotu "CT $vmid" "başarısız: $out"
    fi
done

echo
if ((FAILED)); then
    kotu bitti "$FAILED işlem tamamlanamadı"
    echo
    exit 1
fi
iyi tamam "${#PLAN[@]} CT boyutlandırıldı"
echo
