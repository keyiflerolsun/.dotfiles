#!/usr/bin/env bash
set -euo pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# ── Yardımcılar ────────────────────────────────────────────────────────────────
# Noktalı sayı -> Türkçe (virgüllü) yaz
fmt_tr() {
    # ör: "12.30" -> "12,30"
    local s="$1"
    s="${s/./,}" # sadece ilk noktayı çevir (%.2f çıktısı tek noktalı olur)
    printf "%s" "$s"
}

# HH:MM yaz (tam sayılarla)
hhmm() {
    local h="$1" m="$2"
    printf "%02d:%02d" "$h" "$m"
}

# ── Batarya verisini oku (locale-safe) ─────────────────────────────────────────
BAT_PATH="$(grep -m1 BAT < <(upower -e) || true)"
[[ -n "$BAT_PATH" ]] || {
    kotu batarya bulunamadı; exit 1
}

# upower çıktısını C locale ile (ondalık nokta) al
UPOUT="$(LC_ALL=C upower -i "$BAT_PATH")"

# Sayıları çek ve süreleri hesapla (awk sadece sayısal iş yapar; nokta ondalık)
read -r rate_w rem_h rem_m tot_h tot_m energy_now_wh energy_full_wh < <(
    awk -F: '
    function num(v){ gsub(/[ \tA-Za-z]/,"",v); gsub(/,/, ".", v); return v+0 }
    $1 ~ /^ *energy-rate/ { rate=num($2) }
    $1 ~ /^ *energy-full$/ { full=num($2) }
    $1 ~ /^ *energy[[:space:]]*$/ { now=num($2) }
    $1 ~ /^ *energy:$/     { if (!now) now=num($2) }  # bazı sürümlerde "energy:" olur
    END{
      if (!rate || !full || !now) { print "0 0 0 0 0 0 0"; exit }
      rem = now  / rate
      tot = full / rate
      rh = int(rem);  rm = int((rem-rh)*60 + 0.5)
      th = int(tot);  tm = int((tot-th)*60 + 0.5)
      printf "%.2f %d %d %d %d %.2f %.2f\n", rate, rh, rm, th, tm, now, full
    }
  ' <<< "$UPOUT"
)

# Geçerlilik kontrolü
if [[ "$rate_w" == "0" ]]; then
    baslik "batarya" "$(hostname)"
    uyari güç "0 W okunuyor: şarjda ve dolu olabilir"
    echo

    exit 2
fi

# ── Çıktı (TR formatlı) ───────────────────────────────────────────────────────
# Sayıları TR formata dönüştür
rate_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$rate_w")")"
now_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$energy_now_wh")")"
full_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$energy_full_wh")")"

baslik "batarya" "$(hostname)"
echo
bilgi "ortalama güç" "$rate_tr W"
iyi "kalan süre" "$(hhmm "$rem_h" "$rem_m") · $now_tr Wh"
iyi "tam doluda" "$(hhmm "$tot_h" "$tot_m") · $full_tr Wh"

# ── En çok güç tüketen süreçler (hızlı tahmin) ────────────────────────────────
TOP_N=${TOP_N:-10}          # kaç süreç gösterilsin?
SAMPLE_SEC=${SAMPLE_SEC:-1} # RAPL ölçüm süresi (sn)
HI_FRAC=${HI_FRAC:-0.30}    # kırmızı eşik   (base_w * HI_FRAC)
MID_FRAC=${MID_FRAC:-0.10}  # sarı eşik      (base_w * MID_FRAC)

rapl_cpu_power_w() {
    # Intel RAPL -> CPU paketi enerji sayaçlarından Watt hesapla
    local rapl_base="/sys/class/powercap/intel-rapl:0"
    [[ -r "$rapl_base/energy_uj" ]] || return 1

    local e0 e1 uj W max
    e0=$(< "$rapl_base/energy_uj") || return 1
    sleep "$SAMPLE_SEC"
    e1=$(< "$rapl_base/energy_uj") || return 1

    # sayaç taşması olabilir; max_energy_range_uj ile düzelt
    max=$(cat "$rapl_base/max_energy_range_uj" 2> /dev/null || echo 0)
    if ((e1 < e0)) && ((max > 0)); then
        e1=$((e1 + max))
    fi

    uj=$((e1 - e0)) # microjoule
    W=$(awk -v uj="$uj" -v dt="$SAMPLE_SEC" 'BEGIN{printf "%.2f", (uj/1000000.0)/dt}')
    printf "%s" "$W"

    return 0
}

print_top_consumers_fast() {
    local base_w sum_pcpu mypid temel
    mypid="$$"

    # Öncelik: RAPL CPU gücü; yoksa toplam batarya gücü (rate_w)
    if base_w="$(rapl_cpu_power_w)"; then
        temel="Intel RAPL CPU paketi, ${SAMPLE_SEC} sn örnek"
    else
        base_w="$rate_w"
        temel="toplam batarya gücü"
    fi

    # --- Süreç listesini güvenli şekilde al (ps/top fallback) -------------------
    get_proc_table() {
        local n=$((TOP_N + 1)) out status

        # deneme 1: GNU ps (procps-ng) - tercih edilen
        set +e
        out="$(LC_ALL=C ps -eo pid,pcpu,comm --sort=-pcpu 2> /dev/null)"
        status=$?
        set -e
        if ((status == 0)) && [[ -n "$out" ]]; then
            printf "%s\n" "$out" | head -n "$n"
            return 0
        fi

        # deneme 2: ps axo (bazı sistemlerde --sort yok)
        set +e
        out="$(LC_ALL=C ps axo pid,pcpu,comm 2> /dev/null)"
        status=$?
        set -e
        if ((status == 0)) && [[ -n "$out" ]]; then
            # başlığı koru, gövdeyi %CPU'ya göre sırala
            {
                printf "%s\n" "$out" | head -n 1
                printf "%s\n" "$out" | tail -n +2 | sort -t' ' -k2,2nr | head -n $((TOP_N))
            }
            return 0
        fi

        # deneme 3: top -b -n1 (çoğu yerde mevcut)
        if command -v top > /dev/null 2>&1; then
            # top çıktısından PID, %CPU, COMMAND çek
            # procps top’ta kolonlar: PID ... %CPU ... COMMAND
            out="$(
                LC_ALL=C top -b -n1 2> /dev/null \
                    | awk '
            BEGIN{ header=1 }
            /^ *PID /{ header=0; print "  PID  %CPU COMMAND"; next }
            header==0 && $1 ~ /^[0-9]+$/ {
              pid=$1; pcpu=$9; $1=""; $2=""; $3=""; $4=""; $5=""; $6=""; $7=""; $8=""; $9=""
              sub(/^[ \t]+/,"")
              print pid, pcpu, $0
            }
          ' | sort -k2,2nr
            )"
            if [[ -n "$out" ]]; then
                {
                    printf "  PID  %%CPU COMMAND\n"
                    printf "%s\n" "$out" | head -n "$TOP_N"
                }
                return 0
            fi
        fi

        return 1
    }

    # Kendi shell PID’ini ve "ps" sürecini filtrele; başlığı koru
    local psout
    if ! psout="$(get_proc_table)"; then
        kotu süreçler "ps çıktısı alınamadı"
        return
    fi
    psout="$(
        awk -v mypid="$mypid" '
      NR==1 { print; next }
      $1==mypid || $3=="ps" { next }
      { print }
    ' <<< "$psout"
    )"

    local table
    table="$(tail -n +2 <<< "$psout")"

    # Toplam %CPU’yu hesapla (2. kolon)
    sum_pcpu="$(awk '{sum+=$2} END{printf "%.4f", sum+0}' <<< "$table")"

    bolum "EN ÇOK GÜÇ TÜKETENLER"
    tablo "WATT:7" "CPU %:7" "PID:9" "SÜREÇ:30"
    local seviye w pcpu pid cmd renk
    while IFS=$'\t' read -r seviye w pcpu pid cmd; do
        case $seviye in yuksek) renk=$KIRMIZI ;; orta) renk=$SARI ;; *) renk=$YESIL ;; esac
        satir "$renk" "$(fmt_tr "$w")" '' "$(fmt_tr "$pcpu")" "$SOLUK" "$pid" '' "$cmd"
    done < <(LC_ALL=C awk -v base="$base_w" -v sum="$sum_pcpu" -v hi="$HI_FRAC" -v mid="$MID_FRAC" '
      {
        pid=$1; pcpu=$2; $1=""; $2=""
        sub(/^[ \t]+/,"")
        w = (sum>0) ? base * (pcpu / sum) : 0
        s = (base>0 && w >= base*hi) ? "yuksek" : (base>0 && w >= base*mid) ? "orta" : "dusuk"
        printf "%s\t%.2f\t%.1f\t%s\t%s\n", s, w, pcpu, pid, $0
      }
  ' <<< "$table")
    echo
    sonuk "temel güç" "$(fmt_tr "$base_w") W · $temel; süreçlere CPU payıyla dağıtıldı"
    echo
}

print_top_consumers_fast
