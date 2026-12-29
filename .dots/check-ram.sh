#!/usr/bin/env bash

set -euo pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

baslik "bellek" "$(hostname)"

# ? Modüller (dmidecode)
bolum "MODÜLLER"
sudo -v
tablo "YUVA:28" "BOYUT:8" "HIZ:12" "ÜRETİCİ:14" "PARÇA NO:24" "RANK:4"
sudo dmidecode -t memory | awk '
  BEGIN{OFS="|"; slot=""; size=""; cfgspd=""; vendor=""; part=""; rank=""}
  /^Memory Device/ {
    if (slot!="" || size!="" || cfgspd!="" || vendor!="" || part!="" || rank!="") {
      print slot, size, cfgspd, vendor, part, rank;
    }
    slot=""; size=""; cfgspd=""; vendor=""; part=""; rank="";
  }
  /^[[:space:]]*Locator:/ && $0 !~ /Bank/ {idx=index($0,":"); slot=substr($0,idx+2)}
  /^[[:space:]]*Size:/ {
    if ($0 ~ /No Module Installed/) size="boş";
    else { split($0,a,": "); size=a[2]; }
  }
  /^[[:space:]]*Configured Memory Speed:/ {split($0,a,": "); cfgspd=a[2]}
  /^[[:space:]]*Manufacturer:/ && $0 !~ /Not Specified/ {split($0,a,": "); vendor=a[2]}
  /^[[:space:]]*Part Number:/ {split($0,a,": "); part=a[2]}
  /^[[:space:]]*Rank:/ {split($0,a,": "); rank=a[2]}
  END{
    if (slot!="" || size!="" || cfgspd!="" || vendor!="" || part!="" || rank!="") {
      print slot, size, cfgspd, vendor, part, rank;
    }
  }
' | while IFS='|' read -r yuva boyut hiz uretici parca rank; do
    [[ $boyut == boş ]] && renk=$SOLUK || renk=$YESIL
    satir '' "$yuva" "$renk" "$boyut" "$MAVI" "${hiz:--}" "$SARI" "${uretici:--}" '' "${parca:--}" '' "${rank:--}"
done

# ? Yuvaların durumu (lshw)
bolum "YUVALAR"
tablo "YUVA:28" "DURUM:8" "BOYUT:8" "SAAT:16" "GENİŞLİK:8" "SERİ NO:16"
sudo lshw -C memory 2> /dev/null | awk -v OFS='|' '
  /^\s*\*-bank:/ {
    # önceki bankı yaz
    if (slot != "") {
      if (desc ~ /SODIMM/ || desc ~ /\[empty\]/) {
        if (desc ~ /\[empty\]/) {
          state="boş"; size="-"; speed="-"; width="-"; serial="-"
        } else {
          state="dolu"
          if (size=="") size="-"
          if (speed=="") speed="-"
          if (width=="") width="-"
          if (serial=="") serial="-"
        }
        print slot, state, size, speed, width, serial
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
          state="boş"; size="-"; speed="-"; width="-"; serial="-"
        } else {
          state="dolu"
          if (size=="") size="-"
          if (speed=="") speed="-"
          if (width=="") width="-"
          if (serial=="") serial="-"
        }
        print slot, state, size, speed, width, serial
      }
    }
  }
' | while IFS='|' read -r yuva durum boyut saat genislik seri; do
    [[ $durum == boş ]] && renk=$SOLUK || renk=$YESIL
    satir '' "$yuva" "$renk" "$durum" "$renk" "$boyut" "$MAVI" "$saat" '' "$genislik" "$SOLUK" "$seri"
done

# ? Dizi özeti (inxi)
bolum "ÖZET"
if command -v inxi > /dev/null 2>&1; then
    if [[ -n $MAVI ]]; then inxi -m; else inxi -c 0 -m; fi
else
    uyari inxi "yüklü değil: sudo pacman -S inxi"
fi
echo
