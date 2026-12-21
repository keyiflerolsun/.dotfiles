#!/usr/bin/env bash
set -euo pipefail

# ── Renkler  ───────────────────────────────────────────────────────────────────
B=$'\033[1m';  Z=$'\033[0m'      # Bold / Reset
R=$'\033[31m'; G=$'\033[32m'; Y=$'\033[33m'; C=$'\033[36m'

# ── Yardımcılar ────────────────────────────────────────────────────────────────
# Noktalı sayı -> Türkçe (virgüllü) yaz
fmt_tr() {
  # ör: "12.30" -> "12,30"
  local s="$1"
  s="${s/./,}"           # sadece ilk noktayı çevir (%.2f çıktısı tek noktalı olur)
  printf "%s" "$s"
}

# HH:MM yaz (tam sayılarla)
hhmm() {
  local h="$1" m="$2"
  printf "%02d:%02d" "$h" "$m"
}

# ── Batarya verisini oku (locale-safe) ─────────────────────────────────────────
BAT_PATH="$(upower -e | grep -m1 BAT || true)"
[[ -n "$BAT_PATH" ]] || { echo -e "${R}Batarya bulunamadı.${Z}"; exit 1; }

# upower çıktısını C locale ile (ondalık nokta) al
UPOUT="$(LC_ALL=C upower -i "$BAT_PATH")"

# Sayıları çek ve süreleri hesapla (awk sadece sayısal iş yapar; nokta ondalık)
read -r rate_w rem_h rem_m tot_h tot_m energy_now_wh energy_full_wh < <(
  awk -F: '
    function num(v){ gsub(/[ \tA-Za-z]/,"",v); gsub(/,/, ".", v); return v+0 }
    $1 ~ /^ *energy-rate/ { rate=num($2) }
    $1 ~ /^ *energy-full/ { full=num($2) }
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
  echo -e "${R}Geçerli energy-rate okunamadı (0 W).${Z}"
  exit 2
fi

# ── Çıktı (TR formatlı) ───────────────────────────────────────────────────────
# Sayıları TR formata dönüştür
rate_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$rate_w")")"
now_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$energy_now_wh")")"
full_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$energy_full_wh")")"

echo -e "\n${B}${C}Ortalama güç:${Z} ${rate_tr} W"
echo -e "${G}Kalan süre  :${Z} $(hhmm "$rem_h" "$rem_m")  ( ${now_tr} Wh / ${rate_tr} W )"
echo -e "${Y}Tam doluda  :${Z} $(hhmm "$tot_h" "$tot_m")  ( ${full_tr} Wh / ${rate_tr} W )"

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
  e0=$(<"$rapl_base/energy_uj") || return 1
  sleep "$SAMPLE_SEC"
  e1=$(<"$rapl_base/energy_uj") || return 1

  # sayaç taşması olabilir; max_energy_range_uj ile düzelt
  max=$(<"$rapl_base/max_energy_range_uj" 2>/dev/null || echo 0)
  if (( e1 < e0 )) && (( max > 0 )); then
    e1=$(( e1 + max ))
  fi

  uj=$(( e1 - e0 ))  # microjoule
  W=$(awk -v uj="$uj" -v dt="$SAMPLE_SEC" 'BEGIN{printf "%.2f", (uj/1000000.0)/dt}')
  printf "%s" "$W"
  return 0
}

print_top_consumers_fast() {
  local base_w sum_pcpu mypid
  mypid="$$"

  # Öncelik: RAPL CPU gücü; yoksa toplam batarya gücü (rate_w)
  if base_w="$(rapl_cpu_power_w)"; then :; else base_w="$rate_w"; fi

  # --- Süreç listesini güvenli şekilde al (ps/top fallback) -------------------
  get_proc_table() {
    local n=$((TOP_N+1)) out status

    # deneme 1: GNU ps (procps-ng) - tercih edilen
    set +e
    out="$(LC_ALL=C ps -eo pid,pcpu,comm --sort=-pcpu 2>/dev/null)"
    status=$?
    set -e
    if (( status == 0 )) && [[ -n "$out" ]]; then
      printf "%s\n" "$out" | head -n "$n"
      return 0
    fi

    # deneme 2: ps axo (bazı sistemlerde --sort yok)
    set +e
    out="$(LC_ALL=C ps axo pid,pcpu,comm 2>/dev/null)"
    status=$?
    set -e
    if (( status == 0 )) && [[ -n "$out" ]]; then
      # başlığı koru, gövdeyi %CPU'ya göre sırala
      {
        printf "%s\n" "$out" | head -n 1
        printf "%s\n" "$out" | tail -n +2 | sort -t' ' -k2,2nr | head -n $((TOP_N))
      }
      return 0
    fi

    # deneme 3: top -b -n1 (çoğu yerde mevcut)
    if command -v top >/dev/null 2>&1; then
      # top çıktısından PID, %CPU, COMMAND çek
      # procps top’ta kolonlar: PID ... %CPU ... COMMAND
      out="$(
        LC_ALL=C top -b -n1 2>/dev/null \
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
    echo -e "${R}ps çıktısı alınamadı.${Z}"
    return
  fi
  psout="$(
    awk -v mypid="$mypid" '
      NR==1 { print; next }
      $1==mypid || $3=="ps" { next }
      { print }
    ' <<<"$psout"
  )"

  # Başlık + gövde
  local header table
  header="$(head -n1 <<<"$psout")"
  table="$(tail -n +2 <<<"$psout")"

  # Toplam %CPU’yu hesapla (2. kolon)
  sum_pcpu="$(awk '{sum+=$2} END{printf "%.4f", sum+0}' <<<"$table")"

  # Başlık
  printf "\n%s%-7s  %-8s  %-10s  %s%s\n" "$B" "Watt" "CPU(%)" "PID" "Süreç" "$Z"
  printf "%-7s  %-8s  %-10s  %s\n" "-----" "------" "----------" "-----"

  # Renkli satırlar
  awk -v base="$base_w" -v sum="$sum_pcpu" \
      -v hi="${HI_FRAC:-0.30}" -v mid="${MID_FRAC:-0.10}" \
      -v R="$R" -v Y="$Y" -v G="$G" -v Z="$Z" '
      function color_for(w){
        if (base>0) {
          if (w >= base*hi)  return R;
          if (w >= base*mid) return Y;
          return G;
        }
        return G;
      }
      {
        pid=$1; pcpu=$2; $1=""; $2="";
        sub(/^[ \t]+/,""); cmd=$0
        if (sum>0) w = base * (pcpu / sum); else w = 0
        c = color_for(w)
        printf "%s%-7.2f%s  %-8.1f  %-10s  %s\n", c, w, Z, pcpu, pid, cmd
      }
  ' <<<"$table"

  # Bilgi satırı
  if [[ -n "${base_w}" ]]; then
    if rapl_cpu_power_w >/dev/null 2>&1; then
      echo -e "${G}(Temel güç: Intel RAPL CPU paketi ≈ ${base_w} W; örnek: ${SAMPLE_SEC}s)${Z}"
    else
      base_tr="$(fmt_tr "$(LC_NUMERIC=C printf '%.2f' "$base_w")")"
      echo -e "${Y}(Temel güç: Toplam batarya gücü ≈ ${base_tr} W; süreç başına CPU paylaştırma)${Z}\n"
    fi
  fi
}


print_top_consumers_fast
