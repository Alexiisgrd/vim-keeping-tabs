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
  return filter(['next', 'previous', 'close', 'name'], 'stridx(v:val, a:lead) == 0')
endfunction

nnoremap <silent> <Plug>(keepingtabs-next)     :<C-u>call keepingtabs#move(v:count1)<CR>
nnoremap <silent> <Plug>(keepingtabs-previous) :<C-u>call keepingtabs#move(-v:count1)<CR>
nnoremap <silent> <Plug>(keepingtabs-go)       :<C-u>call keepingtabs#go(v:count1)<CR>
nnoremap <silent> <Plug>(keepingtabs-close)    :<C-u>call keepingtabs#close(0, 0)<CR>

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
      \ 'options': [
      \   {'name': 'keepingtabs_enabled', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show the tabs of the files. 0: not the tabs, the name may stay.'},
      \   {'name': 'keepingtabs_always', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show them for a single file too. 0: from two files.'},
      \   {'name': 'keepingtabs_numbers', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Number the tabs, to go to one with :KeepingTabs 3.'},
      \   {'name': 'keepingtabs_icon', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show the icon of the files, when vim-eye-con is there.'},
      \   {'name': 'keepingtabs_problems', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Show the number of errors and warnings (E2 W1), when vim-lspkit is there.'},
      \   {'name': 'keepingtabs_click', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'A click on a tab goes to it. Turns the mouse on in Normal mode.'},
      \   {'name': 'keepingtabs_keys', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'In Normal mode, 3 alone goes to tab 3. 3dd and 12G work as usual.'},
      \   {'name': 'keepingtabs_delay', 'type': 'number', 'default': 400,
      \    'description': 'Milliseconds to wait after a number, for a command such as the dd of 3dd.'},
      \   {'name': 'keepingtabs_length', 'type': 'number', 'default': 30, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Longest name, in columns; a longer one is cut. 0: no limit.'},
      \   {'name': 'keepingtabs_separator', 'type': 'string', 'default': '|', 'on_change': 'keepingtabs#refresh',
      \    'description': 'What is between two tabs.'},
      \   {'name': 'keepingtabs_name', 'type': 'bool', 'default': 1, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Highlight the name of the current file at the top right, even without the tabs.'},
      \   {'name': 'keepingtabs_name_path', 'type': 'choice', 'default': 'name',
      \    'choices': ['name', 'parent', 'relative', 'full'], 'on_change': 'keepingtabs#refresh',
      \    'description': 'name: main.c. parent: src/main.c. relative: from the current folder. full: the whole path.'},
      \   {'name': 'keepingtabs_name_length', 'type': 'number', 'default': 40, 'on_change': 'keepingtabs#refresh',
      \    'description': 'Longest name at the top right, in columns. 0: half of the screen.'},
      \ ]}

let &cpo = s:save_cpo
unlet s:save_cpo
