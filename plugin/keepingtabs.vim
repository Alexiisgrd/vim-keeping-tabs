" keepingtabs.vim - a tab for each open file, at the top of the screen
" With * when it is modified, and the number of its errors and warnings. The
" name of the current file is highlighted at the right.
" Requires: Vim 8.0 or later.
" License:  MIT (see LICENSE)

if exists('g:loaded_keepingtabs') || &compatible || v:version < 800 || !has('windows')
  finish
endif
let g:loaded_keepingtabs = 1

let s:save_cpo = &cpo
set cpo&vim

command! -bar -bang -nargs=* -complete=customlist,s:complete KeepingTabs
      \ call keepingtabs#command(<bang>0, <f-args>)

function! s:complete(lead, line, pos) abort
  if a:line =~# '^\s*KeepingTabs!\=\s\+new\s'
    return map(getcompletion(a:lead, 'file'), 'fnameescape(v:val)')
  endif
  return filter(['next', 'previous', 'new', 'close', 'focus', 'quit', 'name'], 'stridx(v:val, a:lead) == 0')
endfunction

nnoremap <silent> <Plug>(keepingtabs-next)     :<C-u>call keepingtabs#move(v:count1)<CR>
nnoremap <silent> <Plug>(keepingtabs-previous) :<C-u>call keepingtabs#move(-v:count1)<CR>
nnoremap <silent> <Plug>(keepingtabs-go)       :<C-u>call keepingtabs#go(v:count1)<CR>
nnoremap <silent> <Plug>(keepingtabs-close)    :<C-u>call keepingtabs#close(0, 0)<CR>
nnoremap <silent> <Plug>(keepingtabs-new)      :<C-u>call keepingtabs#new('')<CR>
nnoremap <silent> <Plug>(keepingtabs-focus)    :<C-u>call keepingtabs#focus()<CR>

" Coming from vim-name-drop, now part of this plugin: its settings still work.
for [s:old, s:new] in [['enabled', 'name'], ['path', 'name_path'], ['length', 'name_length']]
  if exists('g:namedrop_' . s:old) && !exists('g:keepingtabs_' . s:new)
    let g:keepingtabs_{s:new} = g:namedrop_{s:old}
  endif
endfor
unlet s:old s:new

" Wait for the vimrc and the other plugins.
if v:vim_did_enter
  call keepingtabs#start()
else
  augroup keepingtabs_start
    autocmd!
    autocmd VimEnter * call keepingtabs#start()
  augroup END
endif

" Options shown in vim-tuner (:Tuner). vim-tuner is not needed: this only
" fills a dictionary.
if !exists('g:tuner_registry')
  let g:tuner_registry = {}
endif
let g:tuner_registry['vim-keeping-tabs'] = {
      \ 'description': 'Tabs of the open files, * if modified, errors and warnings (:KeepingTabs).',
      \ 'description_fr': 'Onglets des fichiers ouverts, * si modifie, erreurs et alertes (:KeepingTabs).',
      \ 'options': [
      \   {'name': 'keepingtabs_enabled', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show the tabs of the files. 0: not the tabs, the name may stay.',
      \    'description_fr': 'Montrer les onglets des fichiers. 0 : pas d''onglets, le nom peut rester.'},
      \   {'name': 'keepingtabs_always', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show them for a single file too. 0: from two files.',
      \    'description_fr': 'Les montrer pour un seul fichier aussi. 0 : a partir de deux fichiers.'},
      \   {'name': 'keepingtabs_numbers', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Number the tabs, to go to one with :KeepingTabs 3.',
      \    'description_fr': 'Numeroter les onglets, pour aller a l''un d''eux avec :KeepingTabs 3.'},
      \   {'name': 'keepingtabs_icon', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show the icon of the files, when vim-eye-con is there.',
      \    'description_fr': 'Montrer l''icone des fichiers, quand vim-eye-con est la.'},
      \   {'name': 'keepingtabs_problems', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show the number of errors and warnings (E2 W1), when vim-lspkit is there.',
      \    'description_fr': 'Montrer le nombre d''erreurs et d''alertes (E2 W1), quand vim-lspkit est la.'},
      \   {'name': 'keepingtabs_click', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'A click on a tab goes to it. Turns the mouse on in Normal mode.',
      \    'description_fr': 'Un clic sur un onglet y va. Active la souris en mode normal.'},
      \   {'name': 'keepingtabs_cross', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'An x at the end of each tab: a click on it closes the tab.',
      \    'description_fr': 'Un x au bout de chaque onglet : un clic dessus ferme l''onglet.'},
      \   {'name': 'keepingtabs_keys', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'In Normal mode, 3 alone goes to tab 3. 3dd and 12G work as usual.',
      \    'description_fr': 'En mode normal, 3 seul va a l''onglet 3. 3dd et 12G marchent comme d''habitude.'},
      \   {'name': 'keepingtabs_delay', 'type': 'number', 'default': 400,
      \    'description': 'Milliseconds to wait after a number, for a command such as the dd of 3dd.',
      \    'description_fr': 'Millisecondes d''attente apres un nombre, pour une commande comme le dd de 3dd.'},
      \   {'name': 'keepingtabs_focus', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'CTRL-W and Up in a window at the top goes to the tabs: arrows, a to add, x to close.',
      \    'description_fr': 'CTRL-W puis Haut dans une fenetre du haut va dans les onglets : fleches, a ajoute, x ferme.'},
      \   {'name': 'keepingtabs_hidden', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Leave a file without writing it: its changes stay in its tab. Sets ''hidden''.',
      \    'description_fr': 'Quitter un fichier sans l''enregistrer : ses changements restent dans son onglet. Active ''hidden''.'},
      \   {'name': 'keepingtabs_quit', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': ':q closes the current tab only; with a single tab, it leaves Vim. :qa always does.',
      \    'description_fr': ':q ferme seulement l''onglet courant ; avec un seul onglet, il quitte Vim. :qa quitte toujours.'},
      \   {'name': 'keepingtabs_length', 'type': 'number', 'default': 30, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Longest name, in columns; a longer one is cut. 0: no limit.',
      \    'description_fr': 'Nom le plus long, en colonnes ; un nom plus long est coupe. 0 : pas de limite.'},
      \   {'name': 'keepingtabs_separator', 'type': 'string', 'default': '|', 'on_change': 'keepingtabs#refresh',
      \    'description': 'What is between two tabs.',
      \    'description_fr': 'Ce qui separe deux onglets.'},
      \   {'name': 'keepingtabs_name', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Highlight the name of the current file at the top right, even without the tabs.',
      \    'description_fr': 'Surligner le nom du fichier courant en haut a droite, meme sans les onglets.'},
      \   {'name': 'keepingtabs_name_path', 'type': 'choice', 'default': 'name',
      \    'choices': ['name', 'parent', 'relative', 'full'], 'on_change': 'keepingtabs#refresh',
      \    'description': 'name: main.c. parent: src/main.c. relative: from the current folder. full: the whole path.',
      \    'description_fr': 'name : main.c. parent : src/main.c. relative : depuis le dossier courant. full : le chemin complet.'},
      \   {'name': 'keepingtabs_name_length', 'type': 'number', 'default': 40, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Longest name at the top right, in columns. 0: half of the screen.',
      \    'description_fr': 'Nom le plus long en haut a droite, en colonnes. 0 : la moitie de l''ecran.'},
      \ ]}

let &cpo = s:save_cpo
unlet s:save_cpo
