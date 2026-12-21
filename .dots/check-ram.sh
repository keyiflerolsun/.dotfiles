#!/usr/bin/env bash

set -euo pipefail

# -------- Renkler --------
BOLD="\033[1m"; RESET="\033[0m"
FG_CYAN="\033[36m"; FG_YEL="\033[33m"; FG_MAG="\033[35m"

line()  { printf "${FG_CYAN}───────────────────────────────────────────────────────────────────────────────────────────────────────────${RESET}\n"; }
title() { printf "${BOLD}${FG_MAG}%s${RESET}\n" "$1"; line; }

printf "\n"

# -------- dmidecode --------
title "dmidecode"

printf "${BOLD}${FG_YEL}%-34s %-8s %-18s %-12s %-24s %-6s${RESET}\n" \
  "Slot" "Size" "Configured Speed" "Vendor" "Part Number" "Rank"

sudo dmidecode -t memory | awk '
  BEGIN{slot=""; size=""; cfgspd=""; vendor=""; part=""; rank=""}
  /^Memory Device/ {
    if (slot!="" || size!="" || cfgspd!="" || vendor!="" || part!="" || rank!="") {
      printf "%-34s %-8s %-18s %-12s %-24s %-6s\n", slot, size, cfgspd, vendor, part, rank;
    }
    slot=""; size=""; cfgspd=""; vendor=""; part=""; rank="";
  }
  /^[[:space:]]*Locator:/ && $0 !~ /Bank/ {idx=index($0,":"); slot=substr($0,idx+2)}
  /^[[:space:]]*Size:/ {
    if ($0 ~ /No Module Installed/) size="Empty";
    else { split($0,a,": "); size=a[2]; }
  }
  /^[[:space:]]*Configured Memory Speed:/ {split($0,a,": "); cfgspd=a[2]}
  /^[[:space:]]*Manufacturer:/ && $0 !~ /Not Specified/ {split($0,a,": "); vendor=a[2]}
  /^[[:space:]]*Part Number:/ {split($0,a,": "); part=a[2]}
  /^[[:space:]]*Rank:/ {split($0,a,": "); rank=a[2]}
  END{
    if (slot!="" || size!="" || cfgspd!="" || vendor!="" || part!="" || rank!="") {
      printf "%-34s %-8s %-18s %-12s %-24s %-6s\n", slot, size, cfgspd, vendor, part, rank;
    }
  }
'

printf "\n"

# -------- lshw --------
title "lshw"

printf "${BOLD}${FG_YEL}%-34s %-10s %-9s %-16s %-8s %-16s${RESET}\n" \
  "Slot" "State" "Size" "Clock" "Width" "Serial"

sudo lshw -C memory 2>/dev/null | awk -v fmt="%-34s %-10s %-9s %-16s %-8s %-16s\n" '
  /^\s*\*-bank:/ {
    # önceki bankı yaz
    if (slot != "") {
      if (desc ~ /SODIMM/ || desc ~ /\[empty\]/) {
        if (desc ~ /\[empty\]/) {
          state="Empty"; size="-"; speed="-"; width="-"; serial="-"
        } else {
          state="SODIMM"
          if (size=="") size="-"
          if (speed=="") speed="-"
          if (width=="") width="-"
          if (serial=="") serial="-"
        }
        printf fmt, slot, state, size, speed, width, serial
      }
    }
    # sıfırla
    desc=""; slot=""; size=""; speed=""; width=""; serial=""; state=""
    next
  }
  /^[[:space:]]*description:/ { sub(/^[[:space:]]*description: /,""); desc=$0; next }
  /^[[:space:]]*slot:/        { split($0,a,": "); slot=a[2]; next }
  /^[[:space:]]*size:/        {
    split($0,a,": "); size=a[2]
    if (size ~ /(KiB|MiB)$/) size=""
    next
  }
  /^[[:space:]]*clock:/       { split($0,a,": "); speed=a[2]; next }
  /^[[:space:]]*width:/       { split($0,a,": "); width=a[2]; next }
  /^[[:space:]]*serial:/      { split($0,a,": "); serial=a[2]; next }
  END {
    if (slot != "") {
      if (desc ~ /SODIMM/ || desc ~ /\[empty\]/) {
        if (desc ~ /\[empty\]/) {
          state="Empty"; size="-"; speed="-"; width="-"; serial="-"
        } else {
          state="SODIMM"
          if (size=="") size="-"
          if (speed=="") speed="-"
          if (width=="") width="-"
          if (serial=="") serial="-"
        }
        printf fmt, slot, state, size, speed, width, serial
      }
    }
  }
'

printf "\n"

# -------- inxi --------
title "inxi"
if command -v inxi >/dev/null 2>&1; then
  inxi -m
else
  printf "${FG_YEL}Uyarı:${RESET} inxi yüklü değil. Kurulum: ${BOLD}sudo pacman -S inxi${RESET}\n"
fi

printf "\n"
