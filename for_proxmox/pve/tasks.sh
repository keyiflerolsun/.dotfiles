#!/usr/bin/env bash
# PBS namespace'leri, vzdump işleri, GC/prune, sync/verify ve son PBS görevleri. Salt okunur.
source "$(dirname "$(readlink -f "$0")")/lib.sh"
need_pve

banner "yedek görevleri" "$(hostname)"
HAS_PBS=0
command -v proxmox-backup-manager &> /dev/null && HAS_PBS=1
pbm() { proxmox-backup-manager "$@" --output-format json 2> /dev/null || echo '[]'; }

# ? PBS namespace'leri
ns_ids() {
    local ids
    ids=$(find "$1/ct" "$1/vm" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2> /dev/null | grep -E '^[0-9]+$' | sort -nu | paste -sd, | sed 's/,/, /g')
    echo "${ids:-boş}"
}

ns_walk() {
    local d
    for d in "$1"/ns/*/; do
        [[ -d $d ]] || continue
        d=${d%/}
        satir "$SARI" "$2└ ${d##*/}" "$YESIL" "$(ns_ids "$d")"
        ns_walk "$d" "$2  "
    done
}

bolum "PBS NAMESPACE'LERİ"
if ((HAS_PBS)); then
    DS_JSON=$(pbm datastore list)
    tablo "DATASTORE / NAMESPACE:28" "CT VE VM:52"
    while IFS=$'\t' read -r ds path; do
        [[ -d $path ]] || continue
        satir "$MAVI" "$ds" "$YESIL" "$(ns_ids "$path")"
        ns_walk "$path" ''
    done < <(jq -r '.[] | [.name, .path] | @tsv' <<< "$DS_JSON")
else
    DS_JSON='[]'
    sonuk yok "bu node'da PBS datastore yok"
fi

# ? PVE yedek işleri (vzdump)
bolum "PVE YEDEK İŞLERİ (VZDUMP)"
JOBS=$(awk -v OFS='\t' '
    function out() { if (id != "") print id, node, storage, sched, vmid, exclude, enabled }
    /^[a-z]+:/      { out(); id = ($1 == "vzdump:") ? $2 : ""; node = "All"; storage = "-"; sched = "-"; vmid = "-"; exclude = "-"; enabled = 1; next }
    $1 == "node"     { node = $2 }
    $1 == "storage"  { storage = $2 }
    $1 == "schedule" { sched = $2 }
    $1 == "vmid"     { vmid = $2 }
    $1 == "exclude"  { exclude = $2 }
    $1 == "enabled"  { enabled = $2 }
    END { out() }' /etc/pve/jobs.cfg 2> /dev/null)
if [[ -n $JOBS ]]; then
    tablo "GÖREV:22" "NODE:8" "HEDEF:12" "ZAMAN:11" "KAPSAM:24"
    while IFS=$'\t' read -r id node storage sched vmid exclude enabled; do
        if [[ $vmid != - ]]; then
            kapsam="+: $vmid"
            k_color=$YESIL
        elif [[ $exclude != - ]]; then
            kapsam="-: $exclude"
            k_color=$KIRMIZI
        else
            kapsam='tümü'
            k_color=$MAVI
        fi
        id_color=$YESIL
        [[ $enabled == 0 ]] && {
            id_color=$SOLUK
            sched='kapalı'
            k_color=$SOLUK
        }
        satir "$id_color" "$id" "$MAVI" "$node" "$SARI" "$storage" "$MOR" "$sched" "$k_color" "$kapsam"
    done <<< "$JOBS"
else
    sonuk yok "kümede yedek işi yok"
fi

# ? Replication (pvesr, bu node kaynak)
REPL=$(pvesh get "/nodes/$(hostname)/replication" --output-format json 2> /dev/null)
if [[ -n $REPL && $REPL != '[]' ]]; then
    bolum "REPLICATION (PVESR)"
    tablo "İŞ:8" "HEDEF:12" "ZAMAN:7" "SON EŞİTLEME:16" "SÜRE:8" "HATA:4" "DURUM:10"
    while IFS=$'\t' read -r id target sched last dur fail state; do
        case $state in
            HATA) S_COLOR=$KIRMIZI ;;
            SYNCING) S_COLOR=$MAVI ;;
            *)
                S_COLOR=$YESIL
                ((fail > 0)) && S_COLOR=$SARI
                ;;
        esac
        satir "$YESIL" "$id" '' "$target" '' "$sched" '' "$last" '' "$dur" '' "$fail" "$S_COLOR" "$state"
    done < <(jq -r '.[] | [.id, .target, (.schedule // "*/15"),
        (if (.last_sync // 0) > 0 then (.last_sync | strflocaltime("%Y-%m-%d %H:%M")) else "-" end),
        (if .duration then ((.duration | floor | tostring) + " sn") else "-" end), (.fail_count // 0),
        (if .pid then "SYNCING" elif .error then "HATA" else "OK" end)] | @tsv' <<< "$REPL")
fi

((HAS_PBS)) || {
    echo; exit 0
}

# ? Datastore bakımı (GC ve prune)
bolum "DATASTORE BAKIMI (GC VE PRUNE)"
ROWS=$(jq -r --argjson pr "$(pbm prune-job list)" '.[] | .name as $n
    | [$n, (."gc-schedule" // "Yok"), ([$pr[] | select(.store == $n) | .schedule][0] // ."prune-schedule" // "Yok")] | @tsv' <<< "$DS_JSON")
if [[ -n $ROWS ]]; then
    tablo "DATASTORE:20" "GC:16" "PRUNE:16"
    while IFS=$'\t' read -r name gc prune; do
        [[ $gc == Yok ]] && C_GC=$KIRMIZI || C_GC=$MAVI
        [[ $prune == Yok ]] && C_PR=$KIRMIZI || C_PR=$MOR
        satir "$SARI" "$name" "$C_GC" "$gc" "$C_PR" "$prune"
    done <<< "$ROWS"
else
    sonuk yok "bakım yapılacak datastore yok"
fi

# ? Sync ve verify
bolum "SYNC VE VERIFY İŞLERİ"
ROWS=$(
    pbm sync-job list | jq -r '.[] | ["Sync", .id, (.store + (if (.ns // "") != "" then "(ns:\(.ns))" else "" end)),
        ((.remote // "") + ":" + (."remote-store" // "-") + (if (."remote-ns" // "") != "" then "(ns:\(."remote-ns"))" else "" end)),
        (.schedule // "Yok")] | @tsv'
    pbm verify-job list | jq -r '.[] | ["Verify", .id, .store, "-", (.schedule // "Yok")] | @tsv'
)
if [[ -n $ROWS ]]; then
    tablo "TİP:6" "GÖREV:18" "HEDEF:26" "KAYNAK:40" "ZAMAN:14"
    while IFS=$'\t' read -r type id target source sched; do
        [[ $type == Sync ]] && {
            T_COLOR=$MAVI
            X_COLOR=$MOR
        } || {
            T_COLOR=$MOR
            X_COLOR=$SOLUK
        }
        satir "$T_COLOR" "$type" "$YESIL" "$id" "$SARI" "$target" "$X_COLOR" "$source" '' "$sched"
    done <<< "$ROWS"
else
    sonuk yok "sync ya da verify işi yok"
fi

# ? Son görevler
bolum "SON GÖREVLER"
# --all olmadan yalnız çalışan görevler gelir
ROWS=$(pbm task list --all --limit 8 | jq -r '.[] | [.worker_type, ((.worker_id // "-") | ltrimstr("-:")),
    (.status // "RUNNING"), (.starttime | strflocaltime("%Y-%m-%d %H:%M:%S"))] | @tsv')
if [[ -n $ROWS ]]; then
    tablo "TİP:16" "HEDEF:42" "BAŞLANGIÇ:19" "DURUM:12"
    while IFS=$'\t' read -r type task_id status start; do
        # uyarılı biten görev "WARNINGS: N" yazar, hata değildir
        case $status in
            OK)
                S_COLOR=$YESIL
                txt='tamam'
                ;;
            RUNNING)
                S_COLOR=$SARI
                txt='çalışıyor'
                ;;
            WARNINGS*)
                S_COLOR=$SARI
                txt="uyarı ${status#WARNINGS: }"
                ;;
            unknown)
                S_COLOR=$SOLUK
                txt='bilinmiyor'
                ;;
            *)
                S_COLOR=$KIRMIZI
                txt='hata'
                ;;
        esac
        case $type in
            syncjob) type='Sync' ;; garbage_collection) type='GC' ;;
            prune) type='Prune' ;; verifyjob | verify) type='Verify' ;;
            backup) type='Yedek' ;; reader) type='Geri Okuma' ;;
        esac
        satir "$MAVI" "$type" '' "$task_id" "$SOLUK" "$start" "$S_COLOR" "$txt"
    done <<< "$ROWS"
else
    sonuk yok "yakın zamanda görev yok"
fi
echo
