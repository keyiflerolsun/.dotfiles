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

# Dal, kaydedilmemiş dosya (kalem), itilmemiş ve alınmamış commit (bulut): tek git çağrısı
_kekik_git() {
  local cikti satir dal kimlik ileri geri degisen=0
  cikti=$(GIT_OPTIONAL_LOCKS=0 command git status --porcelain=v2 --branch --ignore-submodules=dirty 2>/dev/null) || return
  for satir in ${(f)cikti}; do
    case $satir in
      '# branch.oid '*)  kimlik=${satir#\# branch.oid } ;;
      '# branch.head '*) dal=${satir#\# branch.head } ;;
      '# branch.ab '*)   ileri=${${satir#*+}%% *} geri=${satir##*-} ;;
      '#'*)              ;;
      *)                 (( degisen++ )) ;;
    esac
  done
  [[ $dal == '(detached)' ]] && dal=${kimlik[1,7]}
  (( ${#dal} > 32 )) && dal=${dal[1,31]}…
  dal=$'\ue0a0'" ${dal//\%/%%}"
  (( degisen )) && dal+=$' \uf040 '$degisen
  (( ileri )) && dal+=$' \uf0ee '$ileri
  (( geri )) && dal+=$' \uf0ed '$geri
  (( degisen )) && _kekik_kapsul '#444444' '#ffb86c' $dal || _kekik_kapsul '#444444' '#50fa7b' $dal
}

_kekik_ciz() {
  local kod=$? _kekik_satir _kekik_zemin
  (( kod )) && _kekik_kapsul '#ff5555' '#242424' "%B"$'\uf00d'" $kod%b"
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
# Çıkış kodunu öteki precmd'ler değiştirmeden okusun
precmd_functions=(_kekik_ciz ${precmd_functions:#_kekik_ciz})
