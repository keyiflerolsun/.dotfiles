" Zemin Kekik ailesinden, kod renkleri Dracula'dan. Palet tek sözlük olduğu için lightline'ın dracula çubuğu da buradan okur
runtime autoload/dracula.vim
if !exists('g:dracula#palette')
    finish
endif
call extend(g:dracula#palette, {
    \ 'bg':        ['#242424', 235], 'bgdark':    ['#1e1e1e', 234], 'bgdarker': ['#181818', 233],
    \ 'bglight':   ['#333333', 236], 'bglighter': ['#3c3c3c', 237],
    \ 'selection': ['#444444', 238], 'subtle':    ['#4a4a4a', 239]})
runtime colors/dracula_base.vim
let g:colors_name = 'kekik'
highlight LineNr guifg=#8f8f8f ctermfg=245
