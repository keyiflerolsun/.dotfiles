#!/usr/bin/env bash
# Node'un disk, depolama, ZFS, CT/VM ve dataset haritası. Salt okunur.
source "$(dirname "$(readlink -f "$0")")/lib.sh"
need_pve

WARN=0
C_YELLOW=$SARI C_RED=$KIRMIZI # aşınma eşiğinin iki satırını izleme testi bu adlarla okur
banner "node durumu" "$(hostname)"

tab() { numfmt --to=iec --format='%.1f' "$1" | sed -e 's/\.0\([KMGTP]\)$/\1/' -e 's/^0\.0$/0/'; }

# ? Fiziksel diskler
bolum "FİZİKSEL DİSKLER"
tablo "CİHAZ:8" "BOYUT:7" "TİP:5" "ÖMÜR:4" "ROL:28"

while read -r dev size type; do
    # ÖMÜR kullanılan ömürdür; SATA'da Wear_Leveling değeri kalan ömrü verir
    w=''
    if command -v smartctl &> /dev/null; then
        w=$(smartctl -j -a "/dev/$dev" 2> /dev/null | jq -r '
            .nvme_smart_health_information_log.percentage_used
            // ([.ata_smart_attributes.table[]? | select(.id == 177 or .id == 233 or .name == "Wear_Leveling_Count") | 100 - .value][0])
            // empty')
    fi
    W_TEXT='---'
    W_COLOR=$YESIL
    if [[ $w =~ ^[0-9]+$ ]]; then
        W_TEXT="${w}%"
        ((w > 80)) && W_COLOR=$C_YELLOW
        ((w > 90)) && W_COLOR=$C_RED
    fi

    # zfs_member bölümünün LABEL'i havuz adıdır; tek diskte birden çok havuz olabilir (ör. rpool + veri)
    ROLE_TEXT='Depolama'
    ROLE_COLOR=''
    parts=$(lsblk -nro FSTYPE,LABEL,MOUNTPOINT "/dev/$dev")
    pool=$(awk '$1 == "zfs_member" && !seen[$2]++ {printf "%s%s", (n++ ? "," : ""), $2}' <<< "$parts")
    if [[ -n $pool ]]; then
        ROLE_TEXT="ZFS: $pool"
        ROLE_COLOR=$MOR
    elif awk '$NF == "/" {f=1} END {exit !f}' <<< "$parts"; then
        ROLE_TEXT='Sistem (PVE)'
        ROLE_COLOR=$MAVI
    elif grep -q pbs <<< "$parts"; then
        ROLE_TEXT='PBS yedekleme'
        ROLE_COLOR=$SARI
    fi

    satir '' "$dev" '' "$size" '' "$type" "$W_COLOR" "$W_TEXT" "$ROLE_COLOR" "$ROLE_TEXT"
done < <(lsblk -dno NAME,SIZE,TYPE | grep -E '^(sd|nvme)')

# ? Depolama
pool_disk() {
    local d p
    d=$(zpool list -vHP "$1" 2> /dev/null | awk '$1 ~ /^\/dev\// {print $1; exit}')
    [[ -n $d ]] || return 0
    d=$(readlink -f "$d")
    p=$(lsblk -no PKNAME "$d" 2> /dev/null | head -1)
    echo "${p:-${d##*/}}"
}

bolum "DEPOLAMA"
tablo "DEPOLAMA:13" "DİSK:7" "KULLANIM:14" "İÇERİK:34" "DOLULUK:22"

while read -r name type status total used _avail _per; do
    P_DISK='---'
    used_b=$((used * 1024))
    total_b=$((total * 1024))
    # pvesm yalnız pve içeriğini sayar; zfs ve dir için dosya sistemi kullanımı
    case $type in
        zfspool)
            pool=$(storage_get "$name" pool)
            pool=${pool:-$name}
            disk=$(pool_disk "${pool%%/*}")
            P_DISK=${disk:-ZFS}
            {
                read -r u
                read -r a
            } < <(zfs get -Hpo value used,available "$pool" 2> /dev/null)
            [[ $u =~ ^[0-9]+$ && $a =~ ^[0-9]+$ ]] && {
                used_b=$u
                total_b=$((u + a))
            }
            ;;
        pbs)
            P_DISK='Ağ/PBS'
            ;;
        *)
            path=$(storage_get "$name" path)
            if [[ -n $path ]]; then
                read -r total_b used_b < <(df -PB1 "$path" 2> /dev/null | awk 'NR == 2 {print $2, $3}')
                disk=$(df -P "$path" 2> /dev/null | awk 'NR == 2 {print $1}' | grep -Eo 'sd[a-z]+|nvme[0-9]+n[0-9]+' | head -1)
                P_DISK=${disk:-Sistem}
            fi
            ;;
    esac

    CONTENT=$(storage_get "$name" content | sed 's/images/Disk/; s/rootdir/CT/; s/vztmpl/Şablon/; s/backup/Yedek/; s/snippets/Script/; s/import/Aktar/; s/iso/ISO/')
    [[ $type == pbs ]] && NS=$(storage_get "$name" namespace) && [[ -n $NS ]] && CONTENT+=" [$NS]"

    [[ $status == active ]] && COLOR_S=$YESIL || COLOR_S=$KIRMIZI
    if [[ $status == active ]] && ((total_b > 0)); then
        pct_val=$((used_b * 100 / total_b))
        USAGE="$(tab "$used_b")/$(tab "$total_b")"
        COLOR_B=$MAVI
        ((pct_val > 80)) && COLOR_B=$KIRMIZI
        [[ $type == pbs ]] && COLOR_B=$SARI
        FINAL_BAR=$(yuzde "$pct_val" 17)
    else
        USAGE='---'
        FINAL_BAR='kapalı'
        COLOR_B=$SOLUK
    fi

    satir "$COLOR_S" "$name" "$MOR" "$P_DISK" "$MAVI" "$USAGE" "$SARI" "${CONTENT:----}" "$COLOR_B" "$FINAL_BAR"
done < <(pvesm status 2> /dev/null | tail -n +2)

# ? ZFS havuzları
POOLS=$(zpool list -H -o name,health,size,free,capacity 2> /dev/null)
if [[ -n $POOLS ]]; then
    bolum "ZFS HAVUZLARI"
    tablo "HAVUZ:13" "DURUM:8" "BOYUT:8" "BOŞ:8" "DOLULUK:22"
    while read -r pool health size free cap; do
        cap=${cap%\%}
        [[ $health == ONLINE ]] && COLOR_H=$YESIL || {
            COLOR_H=$KIRMIZI
            WARN=1
        }
        ((cap > 80)) && COLOR_C=$KIRMIZI || COLOR_C=$SARI
        satir '' "$pool" "$COLOR_H" "$health" "$MAVI" "$size" "$YESIL" "$free" "$COLOR_C" "$(yuzde "$cap" 17)"
    done <<< "$POOLS"
fi

# ? Bellek, ARC ve takas
bolum "BELLEK, ARC VE TAKAS"
read -r mem_total mem_avail < <(awk '/^MemTotal/ {t=$2} /^MemAvailable/ {a=$2} END {print t*1024, a*1024}' /proc/meminfo)
mem_used=$((mem_total - mem_avail))
mem_pct=$((mem_used * 100 / mem_total))
# doluluk <işlev> <etiket> <kullanılan> <toplam> <yüzde> <not>
doluluk() {
    local d
    printf -v d '%-15s %s' "$(tab "$3") / $(tab "$4")" "$(yuzde "$5" 17)"
    "$1" "$2" "$d  $6"
}
((mem_pct > 85)) && {
    M_DURUM=kotu
    WARN=1
} || M_DURUM=iyi
doluluk "$M_DURUM" RAM "$mem_used" "$mem_total" "$mem_pct" "boş $(tab "$mem_avail")"
read -r arc_size arc_max < <(awk '$1 == "size" {s=$3} $1 == "c_max" {m=$3} END {print s+0, m+0}' /proc/spl/kstat/zfs/arcstats 2> /dev/null)
((arc_max > 0)) && doluluk bilgi ARC "$arc_size" "$arc_max" $((arc_size * 100 / arc_max)) "sınır: /etc/modprobe.d/zfs.conf"
SWAPS=$(awk 'NR > 1 {print $1, $3 * 1024, $4 * 1024}' /proc/swaps)
if [[ -z $SWAPS ]]; then
    sonuk Takas "yok (CT swap sınırları etkisiz)"
fi
while read -r dev size used; do
    [[ -n $dev ]] || continue
    detail=''
    if [[ $dev == /dev/zram* ]]; then
        read -r algo data compr < <(zramctl --raw --noheadings --bytes -o ALGORITHM,DATA,COMPR "$dev" 2> /dev/null)
        # oran yalnız anlamlı veride (1M+) gösterilir; boş aygıtta yanıltıcı
        detail="zram ${algo}"
        ((compr > 0 && data > 1048576)) && detail+=", oran $(awk -v d="$data" -v c="$compr" 'BEGIN {printf "%.1fx", d / c}')"
    fi
    sw_pct=$((size > 0 ? used * 100 / size : 0))
    doluluk bilgi Takas "$used" "$size" "$sw_pct" "${dev##*/}${detail:+, $detail}"
done <<< "$SWAPS"

# Çalışan CT'lerin bellek sınırı ve gerçek kullanımı (cgroup v2): GERÇEK anonim bellek, TEPE açılıştan beri
CT_MEM=$(for f in /etc/pve/lxc/*.conf; do
    [[ -e $f ]] || continue
    id=$(basename "$f" .conf)
    cg=/sys/fs/cgroup/lxc/$id
    [[ -r $cg/memory.max ]] || continue
    lim=$(< "$cg/memory.max")
    [[ $lim == max ]] && continue # sınırsız CT'de oran hesaplanmaz
    anon=$(awk '$1 == "anon" {print $2}' "$cg/memory.stat")
    peak=$(cat "$cg/memory.peak" 2> /dev/null || echo 0)
    swp=$(cat "$cg/memory.swap.current" 2> /dev/null || echo 0)
    oom=$(awk '$1 == "oom_kill" {print $2}' "$cg/memory.events")
    name=$(guest_conf lxc "$id" | sed -n 's/^hostname: //p')
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "${name:-?}" "$lim" "${anon:-0}" "$peak" "$swp" "${oom:-0}"
done)
if [[ -n $CT_MEM ]]; then
    bolum "CT BELLEĞİ"
    tablo "ID:4" "CT ADI:16" "SINIR:7" "GERÇEK:7" "TEPE:7" "TAKAS:7" "GERÇEK / SINIR:18"
    lim_sum=0
    while IFS=$'\t' read -r id name lim anon peak swp oom; do
        lim_sum=$((lim_sum + lim))
        pct_val=$((anon * 100 / lim))
        U_COLOR=$MAVI
        ((pct_val > 70)) && U_COLOR=$SARI
        ((pct_val > 90)) && U_COLOR=$KIRMIZI
        o_txt=''
        ((oom > 0)) && {
            o_txt="OOM:$oom"
            WARN=1
        }
        satir "$YESIL" "$id" '' "$name" "$MAVI" "$(tab "$lim")" "$U_COLOR" "$(tab "$anon")" '' "$(tab "$peak")" '' "$(tab "$swp")" "$U_COLOR" "$(yuzde "$pct_val" 13)" "$KIRMIZI" "$o_txt"
    done < <(sort -n <<< "$CT_MEM")
    sonuk "sınır toplamı" "$(tab "$lim_sum") / RAM $(tab "$mem_total"); sınır üst değerdir, bellek ayırmaz"
fi

# ? CT'ler
bolum "CT'LER"
tablo "ID:4" "CT ADI:16" "DEPOLAMA:13" "KOTA:7" "DOLULUK:18"

MISMATCH=0
declare -a RAW_LINES=()
while read -r vmid status _lock name; do
    [[ -n $name ]] || name=$_lock # Lock sütunu boşsa ad üçüncü alandır
    ct_disk "$vmid" "$status"
    USAGE_TXT='---'
    U_COLOR=''
    if ((CT_USED > 0 && CT_QUOTA > 0)); then
        pct_val=$((CT_USED * 100 / CT_QUOTA))
        U_COLOR=$MAVI
        ((pct_val > 70)) && U_COLOR=$SARI
        ((pct_val > 90)) && U_COLOR=$KIRMIZI
        USAGE_TXT=$(yuzde "$pct_val" 13)
    fi
    if [[ -n $CT_DS && $CT_REFQUOTA =~ ^[0-9]+$ ]] && ((CT_QUOTA > 0 && CT_QUOTA != CT_REFQUOTA)); then
        MISMATCH=1
        WARN=1
        f_size="$CT_SIZE !"
        F_COLOR=$KIRMIZI
    else
        f_size=${CT_SIZE:----}
        F_COLOR=$MAVI
    fi
    [[ $status == running ]] && c_id=$YESIL || c_id=$SOLUK
    satir "$c_id" "$vmid" '' "$name" "$SARI" "${CT_STORE:----}" "$F_COLOR" "$f_size" "$U_COLOR" "$USAGE_TXT"

    if [[ -n $CT_RAW ]] && ((CT_USED > 0)); then
        RAW_LINES+=("imaj|${CT_RAW##*/}|$(tab "$CT_USED")|$CT_STORE")
    fi
done < <(pct list | tail -n +2)
((MISMATCH)) && kotu kota "! işaretli CT'lerde ZFS refquota ile Proxmox .conf değeri farklı; eşitleyin"

# ? Sanal makineler
VM_CONFS=(/etc/pve/qemu-server/*.conf)
if [[ -e ${VM_CONFS[0]} ]]; then
    bolum "SANAL MAKİNELER"
    tablo "ID:4" "VM ADI:16" "DEPOLAMA:13" "BOYUT:7"
    for conf in "${VM_CONFS[@]}"; do
        vmid=${conf##*/}
        vmid=${vmid%.conf}
        vm_conf=$(guest_conf qemu-server "$vmid")
        name=$(sed -n 's/^name: //p' <<< "$vm_conf")
        disk_line=$(grep -E '^(scsi|virtio|sata|ide)[0-9]+:' <<< "$vm_conf" | grep 'size=' | grep -v 'cloudinit\|media=cdrom' | head -n 1)
        size=$(grep -o 'size=[0-9]*[A-Z]' <<< "$disk_line")
        size=${size#size=}
        [[ -n $size ]] || continue
        storage=$(awk '{print $2}' <<< "$disk_line")
        storage=${storage%%:*}
        pid=$(cat "/var/run/qemu-server/$vmid.pid" 2> /dev/null)
        [[ -n $pid ]] && kill -0 "$pid" 2> /dev/null && c_id=$YESIL || c_id=$SOLUK
        satir "$c_id" "$vmid" '' "$name" "$SARI" "$storage" "$MAVI" "$size"
    done
fi

# ? ZFS dataset'leri
bolum "ZFS DATASET'LERİ"

declare -a DS_GUESTS=() DS_OTHERS=()
while read -r ds used kind; do
    short=${ds##*/}
    parent=${ds%%/*}
    # konuk birimi: CT (subvol, şablonu basevol) ve VM (vm, şablonu base) ön ekli ve sayılı; gerisi havuz dataset'i
    case $short in
        subvol-[0-9]* | basevol-[0-9]*)
            guest=1
            tur=CT
            ;;
        vm-[0-9]* | base-[0-9]*)
            guest=1
            tur=VM
            ;;
        *)
            guest=0
            tur=veri
            ;;
    esac
    [[ $kind == volume ]] && ((! guest)) && continue
    line="$tur|$short|$used|$parent"
    if ((guest)); then DS_GUESTS+=("$line"); else DS_OTHERS+=("$line"); fi
done < <(zfs list -H -o name,used,type -t filesystem,volume 2> /dev/null | grep '/')

# boyut_cubugu <1.5G|700M>: G başına bir kare, en çok 10; altı nokta
boyut_cubugu() {
    local num=${1%%[.,A-Za-z]*} n=0
    case $1 in
        *[TP]) n=10 ;;
        *G) n=$((${num:-0} > 10 ? 10 : ${num:-0})) ;;
    esac
    cubuk $((n * 10)) 10
}

tablo "TÜR:4" "AD:24" "KULLANIM:8" "BOYUT:10" "HAVUZ:13"
for line in "${DS_GUESTS[@]}" "${DS_OTHERS[@]}" "${RAW_LINES[@]}"; do
    IFS='|' read -r tur ad used parent <<< "$line"
    satir "$SOLUK" "$tur" '' "$ad" "$SARI" "$used" "$MAVI" "$(boyut_cubugu "$used")" "$SOLUK" "$parent"
done

bolum "HAVUZ AYARLARI"
tablo "HAVUZ:13" "ASHIFT:6" "SIKIŞTIRMA:14" "ATIME:6" "XATTR:6"
while read -r pool; do
    # havuzun ashift'i açıkça verilmediyse 0; gerçek değer vdev'de
    ashift=$(zpool get -Hpo value ashift "$pool" all-vdevs 2> /dev/null | awk '$1 > 0 {print; exit}')
    {
        read -r comp
        read -r cratio
        read -r atime
        read -r xattr
    } < <(zfs get -Ho value compression,compressratio,atime,xattr "$pool" 2> /dev/null)
    A_COLOR=$YESIL
    [[ $atime == on ]] && {
        A_COLOR=$SARI
        WARN=1
    }
    X_COLOR=$YESIL
    [[ $xattr != sa ]] && {
        X_COLOR=$SARI
        WARN=1
    }
    satir '' "$pool" "$MAVI" "$ashift" "$YESIL" "$comp ($cratio)" "$A_COLOR" "$atime" "$X_COLOR" "$xattr"
done < <(zpool list -H -o name 2> /dev/null)

echo
if ((WARN)); then uyari sonuç "renkli değerlere bakın; havuzda atime=off ve xattr=sa beklenir"; else iyi sonuç "her şey yolunda"; fi
echo
