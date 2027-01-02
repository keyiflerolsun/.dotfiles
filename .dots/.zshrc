# Bu Araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# * Dil: ssh oturumunda LANG boş gelirse sistemin ayarı (yoksa tmux UTF-8 açmaz, Nerd Font imleri "_" olur)
[[ -z $LANG && -r /etc/default/locale ]] && source /etc/default/locale && export LANG

# * Path Ayarları (eklentilerden önce: fzf ve uv eklentisi ~/.local/bin'dekini bulsun, sunucularda sistemin fzf'i eski)
export PATH="/usr/local/bin:$PATH"
path=(~/.local/share/gem/ruby/*/bin(N[-1]) $path)  # Ruby sürümü değişince de en yenisi
export PATH="$HOME/.local/bin:$PATH"
export PATH="$HOME/.cargo/bin:$PATH"
export ANDROID_HOME=/opt/android-sdk
export PATH=$PATH:$ANDROID_HOME/cmdline-tools/latest/bin
export PATH=$PATH:$ANDROID_HOME/platform-tools
export PATH=$PATH:$ANDROID_HOME/emulator

export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="" # istem aşağıda, Oh My Zsh'tan sonra

plugins=(
  fzf
  fzf-tab
  web-search
  command-not-found
  fancy-ctrl-z
  colored-man-pages
  sudo
  extract
  zoxide
  docker
  uv
  zsh-autosuggestions
  zsh-syntax-highlighting
)

source $ZSH/oh-my-zsh.sh
[[ -r ~/.config/zsh/kekik.zsh ]] && source ~/.config/zsh/kekik.zsh

# * Geçmiş: oh-my-zsh varsayılanı SAVEHIST=10000. HISTSIZE daha büyük: dolunca önce yinelenenler silinir (hist_expire_dups_first)
HISTSIZE=120000
SAVEHIST=100000

#--------------------------------------------------------------------------------------#
# * http://patorjk.com/software/taag/#p=display&f=Stop&t=Kekik%20Akademi
if [ -z "$TMUX" ]; then
  clear
  echo "\n"
  echo "\t\t\e[38;2;80;250;123m _    _      _     _ _               _              _             _ "
  echo "\t\t\e[38;2;80;250;123m| |  / )    | |   (_) |         /\  | |            | |           (_)"
  echo "\t\t\e[38;2;80;250;123m| | / / ____| |  _ _| |  _     /  \ | |  _ ____  _ | | ____ ____  _ "
  echo "\t\t\e[38;2;80;250;123m| |< < / _  ) | / ) | | / )   / /\ \| | / ) _  |/ || |/ _  )    \| |"
  echo "\t\t\e[38;2;80;250;123m| | \ ( (/ /| |< (| | |< (   | |__| | |< ( ( | ( (_| ( (/ /| | | | |"
  echo "\t\t\e[38;2;80;250;123m|_|  \_)____)_| \_)_|_| \_)  |______|_| \_)_||_|\____|\____)_|_|_|_|"
  echo "\n"
fi
#--------------------------------------------------------------------------------------#

# * Editör: git commit, crontab -e, sudoedit Vim'de açılır
export EDITOR=vim VISUAL=vim

# * colorls
for f in ~/.local/share/gem/ruby/*/gems/colorls-*/lib/tab_complete.sh(N[-1]); do source "$f"; done
alias lc="colorls -lA --sd --gs"
alias l="colorls --gs"
alias lsd="colorls --sd --gs"
alias ltree="colorls --tree --sd --gs"

# * fzf
autoload -Uz is-at-least
# Kekik renkleri, tmux'un oturum seçicisiyle (.tmux.conf.local @oturum-fzf) aynı
FZF_COLORS="bg:-1,bg+:#333333,fg:#ebebeb,fg+:#ebebeb,hl:#ff5555,hl+:#ff5555"
FZF_COLORS+=",info:#78aae6,prompt:#78aae6,pointer:#aaaaaa,marker:#78aae6,spinner:#aaaaaa,header:#ff5555,border:#8a8a8a,label:#ebebeb"
export FZF_DEFAULT_OPTS="--layout=reverse --color=$FZF_COLORS"
is-at-least 0.58 ${$(fzf --version)%% *} && FZF_DEFAULT_OPTS+=" --style=full --tmux 85%,75%"
if (( $+commands[fd] )); then
  export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
fi
# Debian/Ubuntu'da bat'ın adı batcat
export FZF_CTRL_T_OPTS="--preview '${commands[bat]:-${commands[batcat]:-bat}} --color=always --theme=Dracula --style=numbers --line-range=:300 {}' --preview-window=right:65%"
export FZF_ALT_C_OPTS="--preview 'colorls --tree --sd --gs {} | head -100' --preview-window=right:65%"
# ctrl-r: komutun tamamı altta; ctrl-y çalıştırmadan panoya alır (tmux, OSC 52 ya da eldeki araç)
# Araç da uçbirim de yoksa execute sessiz kapanmaz, ileti görünür
export pano_kopyala='
m=$(cat)
if [ -n "${TMUX-}" ] && printf %s "$m" | tmux load-buffer -w - 2>/dev/null; then exit 0; fi
if command -v wl-copy >/dev/null 2>&1 && printf %s "$m" | wl-copy 2>/dev/null; then exit 0; fi
if command -v xclip >/dev/null 2>&1 && printf %s "$m" | xclip -selection clipboard 2>/dev/null; then exit 0; fi
if command -v xsel >/dev/null 2>&1 && printf %s "$m" | xsel --clipboard --input 2>/dev/null; then exit 0; fi
if command -v termux-clipboard-set >/dev/null 2>&1 && printf %s "$m" | termux-clipboard-set 2>/dev/null; then exit 0; fi
if printf "\033]52;c;%s\a" "$(printf %s "$m" | base64 | tr -d "\n")" 2>/dev/null >/dev/tty; then exit 0; fi
echo "kopyalanamadı: pano aracı yok" >&2
exit 1
'
export FZF_CTRL_R_OPTS="--preview 'printf %s {2..}' --preview-window down,5,wrap --preview-wrap-sign '↳ ' --header 'ctrl-y kopyala' \
  --bind 'ctrl-y:execute(printf %s {2..} | sh -c \"\$pano_kopyala\")+abort'"
# Tab tamamlama: tmux içinde imlecin yanında açılır pencere
zstyle ':fzf-tab:*' fzf-command ftb-tmux-popup
zstyle ':fzf-tab:*' fzf-flags "--color=$FZF_COLORS"
zstyle ':fzf-tab:complete:(cd|z):*' popup-min-size 80 12
unset FZF_COLORS
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':fzf-tab:complete:(cd|z):*' fzf-preview 'ls -A --color=always $realpath'

# * C
# colorgrind yalnız masaüstünde kurulu; yoksa valgrind'in kendi adı kalır
(( $+commands[colorgrind] )) && alias valgrind="colorgrind --leak-check=full --show-leak-kinds=all"
alias cc="cc -Wall -Wextra -Werror -std=c11 -pedantic -g -fsanitize=address,undefined"

# * keyiflerolsun
alias p="python3"
alias c="clear"
# Arşiv açmak: extract eklentisi (x dosya.tar.zst)

# Dışarı çıkan bağlantının adresi
alias ipv4="ip -4 route get 1.1.1.1 | sed -n 's/.* src \\([^ ]*\\).*/\\1/p'"
alias ipv6="ip -6 route get 2606:4700:4700::1111 | sed -n 's/.* src \\([^ ]*\\).*/\\1/p'"

# * youtube-dl
alias yt='uvx yt-dlp -f "bestvideo[ext=mp4]+bestaudio[ext=m4a]/bestvideo+bestaudio" --merge-output-format mp4'
alias mp3="uvx yt-dlp -x --embed-thumbnail --audio-format mp3"

# * GPG_KEY
export GPG_TTY=$(tty)

# * tmux
tm() {
  local dir=$1 name
  if [ -z "$dir" ]; then
    dir=$( { print -r -- "$PWD"; tmux ls -F '#{session_path}' 2>/dev/null; fd --type d --max-depth 2 . ~ ~/Projeler 2>/dev/null; } \
      | sed 's:/$::' | awk '!seen[$0]++' \
      | fzf --prompt 'tmux ❯ ' --print-query --bind 'alt-enter:print-query' \
            --preview 'ls -A --color=always {}' \
      | tail -1 ) || return
    [ -n "$dir" ] || return
  fi
  local real=$(realpath -e -- "${dir/#\~/$HOME}" 2>/dev/null)
  [ -d "$real" ] || { print -u2 "tm: dizin yok: $dir"; return 1; }
  dir=$real
  # Dizinde açık oturum varsa (adı başka olsa da) ona geçilir, yoksa ad dizin adıdır
  name=$(tmux ls -F '#{session_path}	#{session_name}' 2>/dev/null | awk -F '\t' -v d="$dir" '$1 == d { print $2; exit }')
  : ${name:=$(basename "$dir" | tr .: __)}

  if [ -z "$TMUX" ]; then
    tmux new-session -As "$name" -c "$dir"
  else
    tmux has-session -t "=$name" 2>/dev/null || tmux new-session -ds "$name" -c "$dir"
    tmux switch-client -t "=$name"
  fi
}

# tmux oturumları (bu makine + Tailscale'deki sunucular) ctrl-g ile: prefix g'nin arayüzü, tmux dışında da (tmux-oturum eklentisi)
[[ -r ~/.tmux/plugins/tmux-oturum/oturum.zsh ]] && source ~/.tmux/plugins/tmux-oturum/oturum.zsh

# * TR dil ayarları
# export LC_ALL=tr_TR.UTF-8
# export LANG=tr_TR.UTF-8
# alias tmux="tmux -u"
# export PYTHONIOENCODING=utf-8
## locale-gen en_US en_US.UTF-8 tr_TR.UTF-8
## dpkg-reconfigure locales

# * Makineye özgü ayarlar (sunucu alias'ları, ulimit …) ~/.zshrc.local'da; ortak dosya her cihazda aynı kalır
[[ ! -f ~/.zshrc.local ]] || source ~/.zshrc.local

# * PATH tekrarsız: iç içe kabukta (tmux, zsh içinde zsh)
typeset -U path && path=($path)
