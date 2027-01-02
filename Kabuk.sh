#!/usr/bin/env bash
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

# Ortak kabuk ortamı: Oh My Zsh ve eklentileri, zsh/tmux/Vim dotfile'ları, Vim eklentileri ve Python dil sunucusu, git kimliği.
# Kurulum betikleri (Sunucu, WSL, Termux, CachyKDE) paketleri kurduktan sonra çağırır; tek başına da koşar, yeniden koşmak güvenlidir.
# Gerekenler: curl, git, zsh, vim; dil sunucusu için python3 ve venv. Varsayılan kabuğu değiştirmez (chsh çağıranda).

# Yüklemek İçin: `curl -fsSL https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/Kabuk.sh | bash`

set -euo pipefail

# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

# Esitle.sh sunuculara aynı listeyi yazar ve onu bu satırdan okur
DOTS=(.zshrc .config/zsh/kekik.zsh .tmux.conf .tmux.conf.local .vimrc .vim/colors/kekik.vim .vim/doc/kisayol.txt .vim/plugin/stdheader.vim .local/lib/KekikStil.sh)
HAM=https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots

# Değişen ya da bozuk bulunan, silinmeden buraya taşınır; klasör yalnız gerekirse açılır
YEDEK=kabuk-yedek-$(date +%Y%m%d-%H%M%S)
GECICI=$(mktemp -d)
temizlik() { rm -rf "$GECICI"; }

# sakla <ev dizinine göre yol>
sakla() {
    [[ -e ~/$1 || -L ~/$1 ]] || return 0
    mkdir -p ~/"$YEDEK/$(dirname "$1")"
    mv ~/"$1" ~/"$YEDEK/$1"
}

# saglam_klon <klasör> [dosya]: yarıda kesilen klonda commit ya da dosya eksiktir; kullanıcının değiştirdiği dosya kusur değildir
saglam_klon() {
    [[ -z ${2:-} || -s $1/$2 ]] || return 1
    # git'siz elle kopyalanan klasör dosyası doluysa sağlamdır
    [[ -d $1/.git ]] || {
        [[ -n $(ls -A "$1" 2> /dev/null) ]]; return
    }
    git -C "$1" rev-parse -q --verify HEAD > /dev/null 2>&1 && [[ -z $(git -C "$1" ls-files -d 2> /dev/null) ]]
}

# ? Dotfile'lar; depodan koşulursa yanındaki .dots'tan. Önce hepsi indirilir: ağ yarıda koparsa eski kurulum bozulmaz
ayar_dosyalari() {
    local f yerel
    yerel=$(dirname "${BASH_SOURCE[0]:-/}")/.dots
    for f in "${DOTS[@]}"; do
        mkdir -p "$GECICI/$(dirname "$f")"
        if [[ -f $yerel/$f ]]; then cp "$yerel/$f" "$GECICI/$f"; else curl -fsSL "$HAM/$f" -o "$GECICI/$f"; fi
    done
    eski_eklentiler
    for f in "${DOTS[@]}"; do
        # Aynı olan dosyaya ve depoya bağlı olana dokunulmaz
        cmp -s "$GECICI/$f" ~/"$f" || [[ ~/$f -ef $yerel/$f ]] && continue
        sakla "$f"
        install -D -m 644 "$GECICI/$f" ~/"$f"
    done
}

# * Eski .zshrc'mizin kullandığı, bugünkünün kullanmadığı klonlar. Yalnız o .zshrc bizimse ve klonda değişiklik yoksa silinir
eski_eklentiler() {
    local depo d
    grep -q 'Bu Araç @keyiflerolsun' ~/.zshrc 2> /dev/null || return 0
    for depo in plugins:zsh-users/zsh-completions plugins:unixorn/fzf-zsh-plugin themes:romkatv/powerlevel10k; do
        d=${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/${depo%%:*}/${depo##*/}
        depo=${depo#*:}
        [[ -d $d/.git ]] && grep -q "${depo#*/}" ~/.zshrc && ! grep -q "${depo#*/}" "$GECICI/.zshrc" || continue
        if [[ $(git -C "$d" remote get-url origin) == *"$depo"* && -z $(git -C "$d" status --porcelain) ]]; then rm -rf "$d"; fi
    done
}

# ? Oh My Zsh (--unattended zsh açmaz, kabuğu değiştirmez; KEEP_ZSHRC yazılan .zshrc'yi bırakır) ve .zshrc'deki eklentilerden
# depoda gelmeyen üçü. Yarım kalmış kurulumun custom klasörü yenisine geçer
zsh_ortami() {
    local kur depo ad
    if [[ ! -s ~/.oh-my-zsh/oh-my-zsh.sh ]]; then
        kur=$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)
        sakla .oh-my-zsh
        ZSH=~/.oh-my-zsh KEEP_ZSHRC=yes sh -c "$kur" "" --unattended
        [[ ! -d ~/$YEDEK/.oh-my-zsh/custom ]] || cp -a ~/"$YEDEK"/.oh-my-zsh/custom/. ~/.oh-my-zsh/custom/
    fi
    EKLENTI=${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins
    for depo in zsh-users/zsh-syntax-highlighting zsh-users/zsh-autosuggestions Aloxaf/fzf-tab; do
        ad=${depo#*/}
        saglam_klon "$EKLENTI/$ad" "$ad.plugin.zsh" && continue
        sakla "${EKLENTI#"$HOME"/}/$ad"
        git clone -q --depth 1 "https://github.com/$depo" "$EKLENTI/$ad"
    done
}

# ? Hedefi kalkmış bağ komutu "bulunamadı"ya düşürür; yalnız kurulum betiklerinin yazdığı hedefler silinir
kirik_baglar() {
    local ad
    for ad in fd bat fzf; do
        [[ -L ~/.local/bin/$ad && ! -e ~/.local/bin/$ad ]] || continue
        case $(readlink ~/.local/bin/$ad) in
            */fdfind | */batcat | */.vim/plugged/fzf/bin/fzf | */.fzf/bin/fzf) rm ~/.local/bin/$ad ;;
        esac
    done
}

# ? Vim eklentileri (vim-plug, ~/.vimrc'deki liste)
# * </dev/null: `curl | bash` koşusunda vim -es betiğin kalanını stdin'den komut diye okur, bash sonra "q: command not found" ile durur
vim_eklentileri() {
    local d
    kirik_baglar
    # * vim-plug var olan klasörü kurulu sayar, yarım klonu onarmaz
    for d in ~/.vim/plugged/*/; do
        d=${d%/}
        [[ -d $d ]] && grep -q "^Plug .*[/']${d##*/}'" ~/.vimrc && ! saglam_klon "$d" && sakla ".vim/plugged/${d##*/}"
    done
    grep -qs 'plug#begin' ~/.vim/autoload/plug.vim || sakla .vim/autoload/plug.vim
    # * qa! indirme düşse de 0 döner; eski eklenti dururken eksik kalanı cquit bildirir
    if ! vim -N -u ~/.vimrc -es -i NONE -c 'PlugInstall --sync' \
        -c 'if !exists("g:plugs") || len(filter(values(g:plugs), "!isdirectory(v:val.dir)")) | cquit | else | qa! | endif' < /dev/null \
        || [[ ! -f ~/.vim/autoload/plug.vim ]]; then
        uyar "Vim eklentileri kurulamadı; elle: vim +'PlugInstall --sync' +qa"
    fi

    # * fzf: Debian/Ubuntu deposundaki sürüm eski (Ubuntu 24.04 0.44, Debian 13 0.60; tmux-oturum'un ctrl-g'si "unknown action: transform"
    #   verir); vim-plug'ın indirdiği güncel binary ~/.local/bin'den önce bulunur, PlugUpdate onu güncel tutar
    if [[ -x ~/.vim/plugged/fzf/bin/fzf ]]; then
        mkdir -p ~/.local/bin && ln -sf ~/.vim/plugged/fzf/bin/fzf ~/.local/bin/fzf
    fi
}

# * Python dil sunucusu (pylsp-all); C'ninki clangd paketinden
dil_sunucusu() {
    (
        D=~/.local/share/vim-lsp-settings/servers/pylsp-all
        # Python sürümü değişince eski sanal ortamın python'u açılmaz, üstüne de kurulamaz
        "$D/venv/bin/python3" -c '' 2> /dev/null || rm -rf "$D/venv"
        mkdir -p "$D" && cd "$D" && bash ~/.vim/plugged/vim-lsp-settings/installer/install-pylsp-all.sh
    ) || uyar "Python dil sunucusu kurulamadı"
}

# ? Git
# * Kimlik yalnız keyiflerolsun kullanıcısında ve ad ile e-postanın ikisi de boşsa yazılır; biri varsa ötekini eklemek iki kişiyi karıştırırdı
git_ayari() {
    if [[ $(id -un) == keyiflerolsun ]] && ! git config --global user.name > /dev/null && ! git config --global user.email > /dev/null; then
        git config --global user.name "keyiflerolsun"
        git config --global user.email "keyiflerolsun@gmail.com"
    fi
    git config --global init.defaultBranch master
    # * Kurulu kimlik yardımcısı kalır: ezilirse kayıtlı giriş kaybolur
    git config --global credential.helper > /dev/null || git config --global credential.helper "cache --timeout=36000"
    git config --global fetch.prune true
    git config --global push.autoSetupRemote true
    git config --global rerere.enabled true
    # * zdiff3 git 2.35 ile geldi; eskisi bilmediği değerde birleştirmeyi durdurur
    if [[ $(printf '2.35\n%s\n' "$(git version | awk '{print $3}')" | sort -V | head -n 1) == 2.35 ]]; then
        git config --global merge.conflictStyle zdiff3
    else
        git config --global merge.conflictStyle diff3
    fi
    # * delta kurulu değilken pager yazılırsa git çıktı vermez
    if command -v delta > /dev/null; then
        git config --global core.pager delta
        git config --global interactive.diffFilter "delta --color-only"
        git config --global delta.navigate true
        # * Kekik renkleri: değişen satırın yazısı düz açık renk, zemini koyu kırmızı ya da yeşil
        git config --global delta.syntax-theme Dracula
        git config --global delta.minus-style '#ebebeb #4a2b2e'
        git config --global delta.minus-emph-style '#ffffff #7a3a3f'
        git config --global delta.plus-style '#ebebeb #26402e'
        git config --global delta.plus-emph-style '#ffffff #2f6b42'
        git config --global delta.file-style 'bold #78aae6'
        git config --global delta.file-decoration-style '#444444 ul'
        git config --global delta.hunk-header-style "line-number syntax"
        git config --global delta.hunk-header-line-number-style '#aaaaaa'
        git config --global delta.hunk-header-decoration-style none
    fi
}

kurulum "kekik kabuk" "zsh, tmux, Vim" 5
adim "zsh, tmux ve Vim ayarları" ayar_dosyalari
adim "Oh My Zsh ve eklentileri" zsh_ortami
adim "Vim eklentileri" vim_eklentileri
adim "Python dil sunucusu" dil_sunucusu
adim "Git" git_ayari
bitti
[[ ! -d ~/$YEDEK ]] || bilgi yedek "değişen ve bozuk dosyaların eskisi: ~/$YEDEK"
git config --global user.name > /dev/null || bilgi git "kimlik yazılmadı: git config --global user.name ve user.email"
