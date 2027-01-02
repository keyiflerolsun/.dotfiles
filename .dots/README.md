# .dots

Ev dizinine kopyalanan yapılandırmalar. Terminal tarafı (zsh, tmux, Vim) tek bir ortam gibi kurulu: aynı pano,
aynı fare, Türkçe Q klavyede AltGr'siz kısayollar. Kurulum betikleri (depo kökündeki README) bunları yerine koyar: dört kurulum betiği önce sistemin paketlerini kurar, sonra
ortak `Kabuk.sh`'ı çağırır (Oh My Zsh ve eklentileri, zsh/tmux/Vim dotfile'ları, Vim eklentileri, Python dil sunucusu, git kimliği).
Kabuk dotfile'larının listesi yalnız `Kabuk.sh`'taki `DOTS` satırındadır; `CachyKDE.sh` ek olarak `.dots`'un tamamını (masaüstü
ayarları, yazı tipleri) kopyalar. Makineye özgü kabuk ayarı `~/.zshrc.local`'da durur; `etc/` makineye özgüdür, kopyalanmaz.
Deponun durduğu makinede dosyalar kopya yerine bağ olabilir (`ln -s`): o zaman hep günceldir, `Kabuk.sh` da bağa dokunmaz.
`Esitle.sh` önce farkı gösterir, `-y` ile yazar; Proxmox node'unda CT'leri ve `for_proxmox/pve` betiklerini de eşitler.

## Birlikte nasıl çalışır

| Konu | Nasıl |
|---|---|
| Renk | Kekik (koyu gri, mavi): tmux çubuğu, zsh istemi, fzf listeleri, git farkı, Konsole ve Termux paleti, mpv, Vim ile VS Code'un zemini; kod renkleri Dracula. tmux içinde 24 bit renk |
| Yazı tipi | JetBrainsMono Nerd Font (`.local/share/fonts`): tmux çubuğunun, Vim ağacının ve zsh isteminin simgeleri |
| Pano | Vim'de `y` ile kopyalanan OSC 52 ile tmux'tan terminalin panosuna gider; ssh'taki sunucuda da aynı |
| Fare | tmux'ta da Vim'de de açık: tıkla, sürükleyip seç, tekerle kaydır, bölme kenarını çek |
| `Ctrl-l` | Kabukta ekranı ve tmux geçmişini temizler; Vim açıkken tmux tuşu Vim'e bırakır (sağ bölmeye geçer) |
| Prefix | tmux'ta yalnız `Ctrl-b`: `Ctrl-a` kabukta satır başına, Vim'de sayı artırmaya kalır |
| Editör | `EDITOR=vim`: git commit, `crontab -e`, `sudoedit` Vim'de açılır |
| Dosya değişimi | tmux pencereye dönüşü Vim'e bildirir (`focus-events`); dışarıda değişen dosya yeniden okunur |

## zsh (`.zshrc`)

Oh-My-Zsh, istem `.config/zsh/kekik.zsh`: kullanıcı, cihaz (root kırmızı, uzaktaki cihaz dolu mavi), dizin, dal ve değişen dosya sayısı; hata
kodu, arka plan işi ve sanal ortam yalnız varsa. Eklentiler: fzf, fzf-tab, zoxide, zsh-autosuggestions, zsh-syntax-highlighting, sudo, extract,
fancy-ctrl-z, docker, uv, web-search, command-not-found, colored-man-pages. Geçmiş 100.000 satır.

| Tuş / komut | İş |
|---|---|
| `Ctrl-r` | geçmiş komutlarda bulanık arama; komutun tamamı altta, `Ctrl-y` çalıştırmadan kopyalar |
| `Ctrl-t` | dosya seçip komut satırına yaz |
| `Alt-c` | dizine bulanık arayarak git |
| `z <ad>` | sık gidilen dizine atla (zoxide) |
| `Tab` | tamamlama listesi fzf'te, dizinde önizlemeyle; tmux içinde imlecin yanında açılır pencere |
| `→` | gri öneriyi kabul et |
| `Esc Esc` | komutun başına `sudo` ekle |
| `Ctrl-z` | arka plandaki işi öne al (aynı tuşla geri) |
| `tm [dizin]` | dizinin tmux oturumuna geç, yoksa aç; dizin verilmezse fzf ile seçilir |
| `Ctrl-g` | makinelerdeki tmux oturumlarını listele, bağlan (tmux-oturum) |

Makineye özgü ayarlar (alias'lar, sınırlar) `~/.zshrc.local`'da; ortak `.zshrc` her cihazda aynı kalır.

## tmux (`.tmux.conf` + `.tmux.conf.local`)

[Oh my tmux!](https://github.com/gpakosz/.tmux) üstüne yalnız farklar `.tmux.conf.local`'da. Çubuk: solda oturum, ortada
pencereler, sağda dizin, makine, işlemci, bellek, disk, pil ve saat; dar ekranda kendiliğinden kısalır. Pencere adında her Claude ve agy
bölmesi için bir işaret durur: yeşil çark çalışıyor, sarı onay imi hazır, kırmızı zil onayını bekliyor (ya da bölmede zil çaldı).

| Tuş (`Ctrl-b` sonra) | İş |
|---|---|
| `c` | bulunulan dizinde yeni pencere |
| `-` / `_` | alta / yana böl |
| ok | bölmeler arasında geç |
| `Shift` + ok | bölmeyi büyüt / küçült (tekrarlanır) |
| `z` | bölmeyi tam ekran yap / geri al |
| `j` | bölmeyi başka pencereye taşı (önizlemeli seçim) |
| `a` | yüzen bölme |
| `g` | oturum seçici (bu makine ve ağdaki makineler) |
| `v` | ekrandaki bağlantıyı seçip aç |
| `Enter` / `p` | kopyalama modu (`v` seç, `y` kopyala) / yapıştır |
| `Ctrl-s` / `Ctrl-r` | oturum düzenini kaydet / geri yükle; Claude bölmeleri kaldığı konuşmayla açılır |
| `I` / `u` | eklentileri kur / güncelle |

Prefix'siz `Alt-1` … `Alt-5` pencere ve bölmelere doğrudan geçer: `Alt-2` ikinci pencerenin sol, `Alt-3` sağ bölmesi; `Alt-4` üçüncü,
`Alt-5` dördüncü pencere.

## Vim (`.vimrc` + `.vim/`)

Boşlukla açılan menü, bulanık dosya ve metin araması, büyüyen seçim, dosya ağacı, git ve dil sunucusu. Ayrıntı ve kısayollar:
[.vim/README.md](.vim/README.md); Vim içinde `boşluk ?` Türkçe kısayol kâğıdını açar.

## Masaüstü (`CachyKDE.sh`; KDE, tema, yazı tipi ve `fontconfig` satırları `KDE.sh` ile de)

| Dosya | Ne |
|---|---|
| `.config/kdeglobals`, `kwinrc`, `kglobalshortcutsrc`, `kcminputrc`, `plasma-…appletsrc`, `plasmashellrc` | KDE Plasma: tema, pencere yöneticisi, kısayollar, imleç ve klavye, panel ve panel görünümü |
| `.config/kdedefaults`, `plasmarc`, `ksplashrc`, `Kvantum/Kekik`, `.local/share/{aurorae/themes,color-schemes}/Kekik*` | Kekik teması (WhiteSur-dark tabanlı, GPL-3.0): Genel Tema varsayılanları, pencere dekorasyonu, renk, saydam Kvantum |
| `.config/konsolerc`, `yakuakerc`, `dolphinrc`, `kiorc`, `.local/share/{konsole,yakuake/skins/Kekik}` | terminal (Kekik renk şeması), açılır terminal (Kekik görünümü), dosya yöneticisi (silme ve çöp onayları) |
| `.config/ksmserverrc`, `spectaclerc` | oturum boş açılır; ekran görüntüsünde işaretleme renkleri |
| `.config/krunnerrc`, `autostart/org.kde.yakuake.desktop` | arama çubuğu ortada, Yakuake oturumla açılır |
| `.config/powerdevilrc`, `klipperrc`, `baloofilerc` | kapak ve güç düğmesi, pano geçmişi, dosya dizini yalnız dosya adlarıyla (yalnız `CachyKDE.sh`) |
| `.config/Code/User` | VS Code ayarları ve kısayolları |
| `.config/mpv`, `easyeffects`, `fontconfig` | oynatıcı (uosc arayüzü), ses düzeltme, renkli emoji önceliği |
| `.config/espanso` | metin genişletme (kişisel eşleme dosyaları depoya girmez) |
| `.local/share/plasma`, `wallpapers/Kekik`, `icons/hicolor`, `.config/kscreenlockerrc` | Kekik Plasma stili, Genel Teması (açılış ve çıkış ekranı), duvar kâğıdı, kilit ekranı, başlatıcı simgesi; panel eklentileri |
| `.themes/Kekik` | Kekik GTK teması (WhiteSur-Dark tabanlı, MIT): GTK 3 ve 4 uygulamaları |
| `.gdbinit` | GDB dashboard |
| `.local/bin` | `batarya` (pil durumu ve kalan süre), `ram` (bellek modülleri ve kullanım), `colorgrind` (renkli valgrind), `agent_panes` (tmux'taki Claude ve agy oturumlarının durumu; çubuktaki işaret ve kayıttan sürdürme), `tailnet-ssh-denetim` (tailnet'teki cihazlarda SSH giriş denetimi, salt okunur), `tailnet-ssh-sikilastir` (dış sunucuda SSH'ı yalnız Tailscale'e kapatır), `acilis_izi` (cihaz sen yokken açılmış mı: açılış/kapanış çizelgesi, girişler, /boot parmak izi; salt okunur) |
| `.local/lib/KekikStil.sh` | Depodaki bütün Bash betiklerinin terminal çıktısı: renkler, başlık, durum satırı, tablo, kurulum adımları (`kurulum`, `adim`, `paket_kur`, `uyar`, `bitti`), Makefile yardımı (`hedefler`). Yeni betik kendi rengini tanımlamaz, bunu `source` eder |

`etc/` makineye özgüdür; `CachyKDE.sh` yalnız `tlp.conf`u, yalnız ThinkPad T14 Gen 5'te kopyalar.
