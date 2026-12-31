#!/usr/bin/env bash
# LXC kök disk kotasını %65 doluluğa göre önerir, onayla uygular.
#   resizer.sh            öneri tablosu ve onay
#   resizer.sh --buyut    sormadan, yalnız ZFS'te ve %75'i geçen CT'yi büyütür (ct-buyut.timer); büyüyecek CT yoksa sessizdir
# Küçültme zamanlayıcıya bırakılmaz: o anki kullanıma bakar, saatlik oynamada kotayı sonraki tepenin altına indirebilir.
# pve küçültmeyi desteklemez: küçültme yalnız ZFS'te refquota ve conf ile.
source "$(dirname "$(readlink -f "$0")")/lib.sh"
need_pve
lock resizer

TARGET_PCT=65
MIN_GB=2
GIB=1073741824
GROW_PCT=75
POOL_FREE_PCT=20 # havuz bundan boşken büyütülür: durmadan yazan bir CT ötekilerin yerini bitirmesin

if [[ ${1:-} == --buyut ]]; then
    failed=0
    while read -r vmid status _lock name; do
        [[ -n $name ]] || name=$_lock
        ct_disk "$vmid" "$status"
        [[ -n $CT_DS && -z $CT_LOCK && -z $CT_TEMPLATE ]] && ((CT_QUOTA > 0 && CT_USED * 100 > CT_QUOTA * GROW_PCT)) || continue
        new="$(((CT_USED * 100 / TARGET_PCT + GIB - 1) / GIB))G"
        pool=${CT_DS%%/*}
        free=$((100 - $(zpool list -Hpo capacity "$pool" || echo 100)))
        if ((free < POOL_FREE_PCT)); then
            kotu "CT $vmid" "$name büyütülmedi: $pool havuzunda %$free boş"
            failed=1
        elif out=$(pct resize "$vmid" rootfs "$new" 2>&1 < /dev/null); then
            iyi "CT $vmid" "$name $CT_SIZE → $new"
        else
            kotu "CT $vmid" "$name büyütülemedi: $out"
            failed=1
        fi
    done < <(pct list | tail -n +2)

    exit "$failed"
fi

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
