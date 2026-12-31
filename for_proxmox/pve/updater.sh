#!/usr/bin/env bash
# Kümedeki node'ları ve çalışan LXC'leri sırayla apt ile günceller; çıktı loga gider.
source "$(dirname "$(readlink -f "$0")")/lib.sh"
need_pve
lock updater

LOG_FILE=/var/log/kekik_updater.log
# conffile sorusu arka planda apt'ı yarıda bırakır; yerel dosya korunur
APT='export DEBIAN_FRONTEND=noninteractive; apt-get update -yq && apt-get -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold dist-upgrade -yq && apt-get autoremove --purge -yq && apt-get autoclean -yq'

ETIKET=24

# Ctrl+C apt'ı yarıda kesmez: süren adım bitince durulur
STOP=0
trap 'STOP=1; echo; uyari durduruluyor "süren adım bitince çıkılacak"' INT

banner "küme güncelleme" "log: $LOG_FILE"
echo
uyari kapsam "bütün node'lar ve çalışan CT'ler güncellenir"
confirm 'Başlansın mı?' || {
    echo
    sonuk iptal "hiçbir şey güncellenmedi"
    echo; exit 0
}

: > "$LOG_FILE"
CTS=$(cluster_cts)

FAILED=0
for node in /etc/pve/nodes/*/; do
    node=${node%/}
    node=${node##*/}
    bolum "${node^^}"

    echo "=== [$(date -Is)] HOST $node" >> "$LOG_FILE"
    rsh "$node" "$APT" < /dev/null >> "$LOG_FILE" 2>&1 &
    if spin_wait $! host "güncelleniyor"; then
        iyi host "güncellendi"
    else
        # bozuk paket bütün kümeye yayılmasın
        kotu host "hata (loga bakın), kalan node'lar atlandı"
        echo

        exit 1
    fi

    while IFS=$'\t' read -r ct_node vmid name status; do
        [[ $ct_node == "$node" ]] || continue
        ((STOP)) && break
        label="CT $vmid ${name:0:16}"
        if [[ $status != running ]]; then
            sonuk "$label" "kapalı, atlandı"
            continue
        fi
        echo "=== [$(date -Is)] CT $vmid ($name) @ $node" >> "$LOG_FILE"
        # ssh stdin'i kapatılmazsa döngünün CT listesini yutar, node başına tek CT güncellenir
        rsh "$node" "pct exec $vmid -- bash -c '$APT'" < /dev/null >> "$LOG_FILE" 2>&1 &
        if spin_wait $! "$label" "güncelleniyor"; then
            iyi "$label" "güncellendi"
        else
            FAILED=$((FAILED + 1))
            kotu "$label" "hata (loga bakın)"
        fi
    done <<< "$CTS"
    ((STOP)) && {
        echo
        uyari durduruldu "kullanıcı isteğiyle"
        echo; exit 130
    }
done

echo
if ((FAILED)); then kotu bitti "$FAILED CT güncellenemedi · log: $LOG_FILE"; else iyi tamam "bütün küme güncel · log: $LOG_FILE"; fi
echo
((FAILED == 0))
