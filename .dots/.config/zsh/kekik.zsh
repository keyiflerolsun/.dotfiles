# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Kekik: renkler ve kapsül biçimi tmux çubuğuyla aynı (.tmux.conf.local). Solda kullanıcı ve cihaz, yer, dal; hata kodu, arka plan işi ve sanal ortam yalnız varsa.
# Simgeler Nerd Font'tan (KDE.sh ve Termux.sh kurar); yazıyı gösteren cihazda olması yeter, sunucuya kurulmaz
# 24 bit bilmeyen terminalde zsh en yakın 256 renge iner
[[ $COLORTERM == (24bit|truecolor) ]] || zmodload zsh/nearcolor 2>/dev/null
setopt prompt_subst
VIRTUAL_ENV_DISABLE_PROMPT=1
# Tek tırnak: çizilen satır değişkende kalır, içindeki ad olduğu gibi yazılır
PROMPT='$_kekik_istem'

# kapsül <zemin> <yazı rengi> <metin>: önceki zeminden sivri uçla, aynı zeminde ince çizgiyle geçer
_kekik_kapsul() {
  if [[ $_kekik_zemin == $1 ]]; then
    _kekik_satir+="%F{#242424}"$'\ue0b1'
  elif [[ -n $_kekik_zemin ]]; then
    _kekik_satir+="%F{$_kekik_zemin}%K{$1}"$'\ue0b0'
  else
    _kekik_satir+="%K{$1}"
  fi

  _kekik_satir+="%F{$2} $3 "
  _kekik_zemin=$1
}

# Süren işlem: birleştirme, rebase (kaçıncı adım), cherry-pick, revert, bisect. Git çağrılmaz, .git'teki dosyaların varlığı yeter
_kekik_islem() {
  local d=$PWD:a g
  until [[ -e $d/.git ]]; do
    [[ $d == / ]] && return
    d=${d:h}
  done
  g=$d/.git
  # Worktree ve alt modülde .git dosyadır, asıl klasörü gösterir
  [[ -f $g ]] && g=${"$(<$g)"#gitdir: } && [[ $g != /* ]] && g=$d/$g
  if [[ -d $g/rebase-merge ]]; then
    islem="rebase $(<$g/rebase-merge/msgnum)/$(<$g/rebase-merge/end)" asil=${"$(<$g/rebase-merge/head-name)"#refs/heads/}
  elif [[ -d $g/rebase-apply ]]; then
    islem="rebase $(<$g/rebase-apply/next)/$(<$g/rebase-apply/last)"
    [[ -f $g/rebase-apply/head-name ]] && asil=${"$(<$g/rebase-apply/head-name)"#refs/heads/}
  elif [[ -f $g/MERGE_HEAD ]]; then
    islem=merge
  elif [[ -f $g/CHERRY_PICK_HEAD ]]; then
    islem=cherry-pick
  elif [[ -f $g/REVERT_HEAD ]]; then
    islem=revert
  elif [[ -f $g/BISECT_LOG ]]; then
    islem=bisect
  fi
}

# Dal (daldan kopukken etiket ya da commit), süren işlem, çakışan dosya (ünlem), commit'e hazır (tik) ve hazır olmayan (kalem) dosya,
# itilmemiş ve alınmamış commit (bulut): tek git çağrısı, yalnız daldan kopukken etiket için ikincisi
_kekik_git() {
  local cikti satir dal kimlik ileri geri islem asil simge=$'\ue0a0' renk='#50fa7b' hazir=0 degisen=0 cakisan=0
  cikti=$(GIT_OPTIONAL_LOCKS=0 command git status --porcelain=v2 --branch --ignore-submodules=dirty 2>/dev/null) || return
  for satir in ${(f)cikti}; do
    case $satir in
      '# branch.oid '*)  kimlik=${satir#\# branch.oid } ;;
      '# branch.head '*) dal=${satir#\# branch.head } ;;
      '# branch.ab '*)   ileri=${${satir#*+}%% *} geri=${satir##*-} ;;
      '#'*)              ;;
      'u '*)             (( cakisan++ )) ;;
      '? '*)             (( degisen++ )) ;;
      *)                 [[ $satir[3] != . ]] && (( hazir++ )); [[ $satir[4] != . ]] && (( degisen++ )) ;;
    esac
  done
  _kekik_islem
  if [[ $dal == '(detached)' ]]; then
    dal=${asil:-${kimlik[1,7]}}
    if [[ -z $islem ]] && cikti=$(command git describe --tags --exact-match 2>/dev/null); then dal=$cikti simge=$'\uf02b'; fi
  fi
  (( ${#dal} > 32 )) && dal=${dal[1,31]}…
  dal="$simge ${dal//\%/%%}"
  [[ -n $islem ]] && dal+=" %B$islem%b"
  (( cakisan )) && dal+=$' \uf071 '$cakisan
  (( hazir )) && dal+=$' \uf00c '$hazir
  (( degisen )) && dal+=$' \uf040 '$degisen
  (( ileri )) && dal+=$' \uf0ee '$ileri
  (( geri )) && dal+=$' \uf0ed '$geri
  (( hazir + degisen )) || [[ -n $islem ]] && renk='#ffb86c'
  (( cakisan )) && renk='#ff7b7b'
  _kekik_kapsul '#444444' $renk $dal
}

# On saniyeyi aşan komutun süresi
_kekik_basla() { _kekik_an=$SECONDS }
_kekik_sure() {
  local -i s=$(( SECONDS - ${_kekik_an:-$SECONDS} ))
  unset _kekik_an
  (( s < 10 )) && return
  if (( s >= 3600 )); then
    _kekik_kapsul '#444444' '#d3d3d3' $'\uf017'" $(( s / 3600 )) sa $(( s % 3600 / 60 )) dk"
  elif (( s >= 60 )); then
    _kekik_kapsul '#444444' '#d3d3d3' $'\uf017'" $(( s / 60 )) dk $(( s % 60 )) sn"
  else
    _kekik_kapsul '#444444' '#d3d3d3' $'\uf017'" $s sn"
  fi
}

_kekik_ciz() {
  local kod=$? _kekik_satir _kekik_zemin
  (( kod )) && _kekik_kapsul '#ff5555' '#242424' "%B"$'\uf00d'" $kod%b"
  _kekik_sure
  (( ${#jobstates} )) && _kekik_kapsul '#444444' '#8be9fd' $'\uf013'" ${#jobstates}"
  # Kullanıcı ince ve açık gri, cihaz kalın ve mavi; root kırmızı, uzaktaki cihaz dolu mavi zeminde
  (( EUID == 0 )) && _kekik_kapsul '#ff5555' '#242424' '%B%n%b' || _kekik_kapsul '#444444' '#d3d3d3' '%n'
  [[ -n $SSH_CONNECTION ]] && _kekik_kapsul '#78aae6' '#242424' '%B%m%b' || _kekik_kapsul '#444444' '#78aae6' '%B%m%b'
  [[ -n $VIRTUAL_ENV ]] && _kekik_kapsul '#444444' '#bd93f9' $'\ue73c'" ${${VIRTUAL_ENV:t}//\%/%%}"
  _kekik_kapsul '#333333' '#ebebeb' '%(5~|…/%3~|%~)'
  _kekik_git
  _kekik_istem="$_kekik_satir%k%F{$_kekik_zemin}"$'\ue0b0'"%f "
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _kekik_ciz
add-zsh-hook preexec _kekik_basla
# Çıkış kodunu öteki precmd'ler değiştirmeden okusun
precmd_functions=(_kekik_ciz ${precmd_functions:#_kekik_ciz})
