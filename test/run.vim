" Run the tests from the root of the repository:
"
"   test/run.sh [path/to/vim]
"
" The exit code is 0 when every test passes.

set nocompatible t_Co=256 encoding=utf-8 hidden noswapfile
let s:root = expand('<sfile>:p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
set columns=80 lines=24
set tabline=mine showtabline=1
let g:keepingtabs_name = 0
let g:keepingtabs_cross = 0
runtime plugin/keepingtabs.vim
call keepingtabs#start()

let s:results = []

" The first line of the screen.
function! s:screen() abort
  redraw
  return substitute(join(map(range(1, &columns), 'nr2char(screenchar(1, v:val))'), ''), '\s\+$', '', '')
endfunction

function! s:set(name, value) abort
  let g:['keepingtabs_' . a:name] = a:value
  call keepingtabs#refresh()
endfunction

function! s:reset() abort
  for name in filter(keys(g:), 'v:val =~# "^keepingtabs_"')
    unlet g:[name]
  endfor
  " The name at the right has its own tests.
  let g:keepingtabs_name = 0
  let g:keepingtabs_cross = 0
  call keepingtabs#refresh()
endfunction

" Only these files, the first one is shown.
function! s:open(names) abort
  silent! tabonly!
  silent! only!
  enew!
  let blank = bufnr('%')
  for name in a:names
    execute 'silent badd' fnameescape(name)
  endfor
  execute 'silent buffer' fnameescape(a:names[0])
  for nr in range(1, bufnr('$'))
    if bufexists(nr) && index(a:names, bufname(nr)) < 0
      execute 'silent! bwipeout!' nr
    endif
  endfor
  " Buffers keep their number from a test to the next one: use the order.
  let s:order = keepingtabs#files()
endfunction

function! Test_line() abort
  call s:open(['a1.txt', 'b1.txt', 'c1.txt'])
  call assert_equal(' 1 a1.txt | 2 b1.txt | 3 c1.txt', s:screen())
  call setline(1, 'x')
  call assert_equal(' 1 a1.txt* | 2 b1.txt | 3 c1.txt', s:screen())
  buffer b1.txt
  call assert_equal(' 1 a1.txt* | 2 b1.txt | 3 c1.txt', s:screen())
  " The selected tab has its own color.
  call assert_notequal(screenattr(1, 5), screenattr(1, 16))
  call assert_equal(screenattr(1, 5), screenattr(1, 27))
  " In the background: Vim 8.0 does not draw the line by itself.
  badd d1.txt
  call assert_equal(' 1 a1.txt* | 2 b1.txt | 3 c1.txt | 4 d1.txt', s:screen())
  bwipeout d1.txt
  call assert_equal(' 1 a1.txt* | 2 b1.txt | 3 c1.txt', s:screen())
  silent file new1.txt
  call assert_match(' 2 new1\.txt ', s:screen())
  call s:set('numbers', 0)
  call s:set('separator', '')
  call assert_match('^ a1\.txt\*  new1\.txt  c1\.txt', s:screen())
  call s:reset()
endfunction

function! Test_names() abort
  call s:open(['src/main.c', 'test/main.c', 'x/deep/same.c', 'y/deep/same.c', '100%#Error#.txt'])
  set columns=120
  let line = s:screen()
  call assert_match(' 1 src/main\.c | 2 test/main\.c | 3 x/deep/same\.c | 4 y/deep/same\.c | 5', line)
  call assert_match('5 100%#Error#\.txt', s:screen())
  set columns=80
  call s:open(['a-very-long-name-that-does-not-fit-in-a-tab.txt'])
  call assert_equal(' 1 ..at-does-not-fit-in-a-tab.txt', s:screen())
  call s:set('length', 0)
  call assert_equal(' 1 a-very-long-name-that-does-not-fit-in-a-tab.txt', s:screen())
  call s:reset()
endfunction

function! Test_many() abort
  call s:open(map(range(1, 30), '"file" . v:val . ".txt"'))
  for number in [1, 15, 30, 14, 2, 29, 1]
    call keepingtabs#go(number)
    let line = s:screen()
    call assert_match(' ' . number . ' file' . number . '\.txt\%( \|$\)', line, number)
    call assert_true(strlen(line) <= 80, line)
    call assert_equal(number > 1 && line !~# ' 1 file1\.txt', line =~# '^ <\d', line)
    call assert_equal(line !~# '30 file30\.txt', line =~# ' \d\+>$', line)
  endfor
  " Narrow and wide screens, with colors for each tab.
  function! TestAll(buffer) abort
    return [1, 2, 3, 4]
  endfunction
  call s:set('source', 'TestAll')
  for size in [20, 40, 200, 400]
    let &columns = size
    for number in [1, 30, 15]
      call keepingtabs#go(number)
      call assert_match((size > 20 ? 'file' : '') . number . '\.txt', s:screen(), size . ' ' . number)
    endfor
  endfor
  set columns=80
  call s:reset()
endfunction

function! TestCount(buffer) abort
  let s:calls = get(s:, 'calls', 0) + 1
  return get(g:test_counts, bufname(a:buffer), [0, 0, 0, 0])
endfunction

function! TestBroken(buffer) abort
  let s:broken_calls = get(s:, 'broken_calls', 0) + 1
  throw 'oops'
endfunction

function! Test_problems() abort
  call s:open(['a2.txt', 'b2.txt'])
  let g:test_counts = {'a2.txt': [2, 1, 5, 5], 'b2.txt': [0, 3, 0, 0]}
  call s:set('source', 'TestCount')
  call assert_equal(' 1 a2.txt E2 W1 | 2 b2.txt W3', s:screen())
  call assert_notequal(screenattr(1, 4), screenattr(1, 11))
  call assert_notequal(screenattr(1, 4), screenattr(1, 14))
  " The event of vim-lspkit.
  let g:test_counts = {}
  doautocmd <nomodeline> User LspkitDiagnostics
  call assert_equal(' 1 a2.txt | 2 b2.txt', s:screen())
  let g:test_counts = {'a2.txt': [1, 0]}
  call s:set('problems', 0)
  call assert_equal(' 1 a2.txt | 2 b2.txt', s:screen())
  call s:set('problems', 1)
  call s:set('source', 'TestBroken')
  call s:screen()
  call assert_equal(' 1 a2.txt | 2 b2.txt', s:screen())
  call assert_equal(1, s:broken_calls)
  call assert_equal(['TestBroken'], keys(keepingtabs#errors()))
  call s:reset()
endfunction

function! Test_special() abort
  call s:open(['a3.txt', 'b3.txt'])
  " A window that is not a file: the tab of the last file stays selected.
  call s:screen()
  let selected = screenattr(1, 5)
  new
  setlocal buftype=nofile
  call assert_equal(' 1 a3.txt | 2 b3.txt', s:screen())
  call assert_equal(selected, screenattr(1, 5))
  " Moving from it opens the file in the window of the files.
  KeepingTabs next
  call assert_equal(['b3.txt', 2], [bufname('%'), winnr()])
  call assert_equal(2, winnr('$'))
  only
  tabnew
  setlocal nobuflisted
  call assert_match(' 1 a3\.txt | 2 b3\.txt \+tab 2/2$', s:screen())
  tabclose
endfunction

function! Test_moves() abort
  call s:open(['a4.txt', 'b4.txt', 'c4.txt'])
  KeepingTabs next
  call assert_equal('b4.txt', bufname('%'))
  KeepingTabs next 2
  call assert_equal('a4.txt', bufname('%'))
  KeepingTabs previous
  call assert_equal('c4.txt', bufname('%'))
  KeepingTabs 2
  call assert_equal('b4.txt', bufname('%'))
  call assert_match('no tab 9', execute('KeepingTabs 9'))
  call assert_match('unknown command', execute('KeepingTabs what'))
  nmap gb <Plug>(keepingtabs-go)
  nmap gn <Plug>(keepingtabs-next)
  call feedkeys('3gb', 'tx')
  call assert_equal('c4.txt', bufname('%'))
  call feedkeys('2gn', 'tx')
  call assert_equal('b4.txt', bufname('%'))
  " Without 'hidden', a modified file stays, and the reason is told.
  set nohidden
  call setline(1, 'x')
  call assert_match('E37.*set hidden', substitute(execute('KeepingTabs next'), '\n', ' ', 'g'))
  call assert_equal('b4.txt', bufname('%'))
  set hidden
endfunction

function! Test_close() abort
  call s:open(['a5.txt', 'b5.txt', 'c5.txt'])
  split
  vsplit c5.txt
  wincmd p
  " The windows stay.
  KeepingTabs close
  call assert_equal(3, winnr('$'))
  call assert_equal(' 1 b5.txt | 2 c5.txt', s:screen())
  call assert_equal('b5.txt', bufname('%'))
  call setline(1, 'x')
  call assert_match('has changes', execute('KeepingTabs close'))
  call assert_equal(1, buflisted('b5.txt'))
  KeepingTabs! close
  call assert_equal(' 1 c5.txt', s:screen())
  KeepingTabs close 1
  call assert_equal(3, winnr('$'))
  call assert_equal(' 1 [No Name]', s:screen())
  only
endfunction

" Keys typed in the tabs; the last one leaves them.
function! s:tabs(keys) abort
  call feedkeys(a:keys, 't')
  call keepingtabs#focus()
endfunction

function! Test_new() abort
  call s:open(['a6.txt', 'b6.txt'])
  KeepingTabs new c6.txt
  call assert_equal(' 1 a6.txt | 2 b6.txt | 3 c6.txt', s:screen())
  KeepingTabs new
  call assert_equal(' 1 a6.txt | 2 b6.txt | 3 c6.txt | 4 [No Name]', s:screen())
  call assert_match('already empty', execute('KeepingTabs new'))
  call assert_equal(4, len(keepingtabs#files()))
endfunction

function! Test_hidden() abort
  " The tests need 'hidden': it is not the plugin that sets it.
  set nohidden
  call s:reset()
  call assert_equal(1, &hidden)
  call s:open(['a7.txt', 'b7.txt'])
  call setline(1, 'changed')
  KeepingTabs 2
  call assert_equal('b7.txt', bufname('%'))
  call assert_equal(' 1 a7.txt* | 2 b7.txt', s:screen())
  KeepingTabs 1
  call assert_equal('changed', getline(1))
  set nomodified
  call s:set('hidden', 0)
  call assert_equal(0, &hidden)
  set hidden
  call s:set('hidden', 1)
  call s:set('enabled', 0)
  call assert_equal(1, &hidden)
  call s:reset()
endfunction

function! Test_quit() abort
  call s:open(['a8.txt', 'b8.txt', 'c8.txt'])
  " In a script, Vim expands the abbreviations of the first keys only.
  call feedkeys(":q\<CR>", 'tx')
  call assert_equal(' 1 b8.txt | 2 c8.txt', s:screen())
  " A window more: it is the window that closes.
  split
  KeepingTabs quit
  call assert_equal([1, 2], [winnr('$'), len(keepingtabs#files())])
  " An explorer does not count.
  topleft vnew
  setlocal buftype=nofile nobuflisted
  wincmd p
  call setline(1, 'x')
  call assert_match('has changes', execute('KeepingTabs quit'))
  call assert_equal(' 1 b8.txt* | 2 c8.txt', s:screen())
  KeepingTabs quit!
  call assert_equal([2, ' 1 c8.txt'], [winnr('$'), s:screen()])
  only
  " Written, then closed.
  let file = tempname()
  execute 'edit' file
  call setline(1, 'written')
  KeepingTabs wq
  call assert_equal([['written'], ' 1 c8.txt'], [readfile(file), s:screen()])
  execute 'edit' file
  call setline(1, 'again')
  KeepingTabs x
  call assert_equal([['again'], ' 1 c8.txt'], [readfile(file), s:screen()])
  call delete(file)
  " Only a command of its own.
  let g:keys = ''
  call feedkeys(":let g:keys = 'q x'\<CR>", 'tx')
  call assert_equal('q x', g:keys)
  " The last file, with an explorer: it stays while it has changes.
  topleft vnew
  setlocal buftype=nofile nobuflisted
  wincmd p
  call setline(1, 'x')
  call assert_match('has changes', execute('KeepingTabs quit'))
  call assert_equal(2, winnr('$'))
  set nomodified
  only
  call s:set('quit', 0)
  call assert_equal('', maparg('q', 'c', 1))
  cnoreabbrev q mine
  call s:set('quit', 1)
  call assert_equal('mine', maparg('q', 'c', 1))
  cunabbrev q
  call s:reset()
endfunction

function! Test_focus() abort
  call s:open(['a9.txt', 'b9.txt', 'c9.txt'])
  call s:tabs("\<Right>l\<CR>")
  call assert_equal('c9.txt', bufname('%'))
  call s:tabs("\<Right>\<Down>")
  call assert_equal('a9.txt', bufname('%'))
  call s:tabs("2\<Esc>")
  call assert_equal('b9.txt', bufname('%'))
  " Add and close.
  call s:tabs("ad9.txt\<CR>\<CR>")
  call assert_equal(' 1 a9.txt | 2 b9.txt | 3 c9.txt | 4 d9.txt', s:screen())
  call s:tabs("a\<Esc>\<Home>x\<CR>")
  call assert_equal(' 1 b9.txt | 2 c9.txt | 3 d9.txt', s:screen())
  call s:tabs("nn\<CR>")
  call assert_equal(4, len(keepingtabs#files()))
  call s:tabs("xx\<CR>")
  call assert_equal(' 1 b9.txt | 2 c9.txt', s:screen())
  " Changes are not lost without asking.
  call setline(1, 'x')
  let changed = bufnr('%')
  call s:tabs("x\<Esc>\<CR>")
  call assert_equal([1, 1], [buflisted(changed), &modified])
  call s:tabs("xx\<CR>")
  call assert_equal(0, buflisted(changed))
  let file = tempname()
  execute 'edit' file
  call setline(1, 'kept')
  call s:tabs("xw\<CR>")
  call assert_equal([['kept'], 0], [readfile(file), buflisted(file)])
  call delete(file)
  " The colors come back.
  call s:screen()
  call assert_notmatch('Focus', keepingtabs#line())
  call s:open(['a9.txt', 'b9.txt'])
endfunction

function! Test_up() abort
  call s:open(['e1.txt', 'e2.txt'])
  call assert_match('up(', maparg('<C-w><Up>', 'n'))
  split
  wincmd j
  " The window above first, then the tabs.
  call feedkeys("\<C-w>\<Up>", 'tx')
  call assert_equal([1, 'e1.txt'], [winnr(), bufname('%')])
  call feedkeys("\<C-w>\<Up>\<Right>\<CR>", 'tx')
  call assert_equal([1, 'e2.txt'], [winnr(), bufname('%')])
  call feedkeys("\<C-w>k\<Left>\<C-w>\<Down>", 'tx')
  call assert_equal([1, 'e1.txt'], [winnr(), bufname('%')])
  only
  call s:set('focus', 0)
  call assert_equal('', maparg('<C-w><Up>', 'n'))
  call s:reset()
endfunction

function! TestRight() abort
  return 'right%'
endfunction

function! Test_parts() abort
  call s:open(['a6.txt'])
  call s:set('parts', {'name': {'text': 'TestRight', 'group': 'Title'}, 'bad': {'text': 'NoSuch'}, 'worse': 3})
  call assert_match('^ 1 a6\.txt \+right%$', s:screen())
  call assert_equal(['NoSuch'], keys(keepingtabs#errors()))
  call s:reset()
endfunction

" What is highlighted at the right.
function! s:right() abort
  return matchstr(s:screen(), '\S\+$')
endfunction

function! Test_name() abort
  call s:open(['src/deep/main.c', 'b2.txt'])
  call s:set('name', 1)
  call assert_match('^ 1 main\.c | 2 b2\.txt \+main\.c$', s:screen())
  call assert_equal(synIDattr(synIDtrans(hlID('KeepingTabsName')), 'name'), 'Search')
  call assert_notequal(screenattr(1, 30), screenattr(1, &columns - 3))
  call assert_equal(screenattr(1, &columns), screenattr(1, &columns - 7))
  for [path, text] in [['parent', 'deep/main.c'], ['relative', 'src/deep/main.c'], ['nonsense', 'main.c']]
    call s:set('name_path', path)
    call assert_equal(text, s:right(), path)
  endfor
  call s:set('name_path', 'full')
  call s:set('name_length', 0)
  call assert_match('/main\.c$', keepingtabs#name())
  call s:set('name_path', 'name')
  execute 'silent file' fnameescape('100%#Error#.c')
  call assert_equal('100%#Error#.c', s:right())
  silent file a-very-long-name-that-takes-more-than-its-share.txt
  call s:set('name_length', 12)
  call assert_equal('..-share.txt', s:right())
  call s:set('name_length', 500)
  for size in [12, 30, 60, 80]
    let &columns = size
    let text = keepingtabs#name()
    call assert_true(strlen(text) <= max([size / 2 - 2, 4]) && text =~# 'xt$', size . text)
  endfor
  " In the window of a tool, the last file.
  buffer b2.txt
  new
  setlocal buftype=nofile
  silent file explorer
  call assert_equal('b2.txt', s:right())
  " vim-name-drop is still there: not twice.
  close
  call s:set('parts', {'name': {'text': 'TestRight', 'group': 'Title'}})
  call assert_match('^ 1 \S\+ | 2 b2\.txt \+' . TestRight() . '$', s:screen())
  call s:reset()
endfunction

function! Test_name_alone() abort
  call s:open(['one.c', 'two.c'])
  " The 'tabline' of the user stays.
  let g:keepingtabs_name = 1
  KeepingTabs
  call assert_equal(['mine', 1], [&tabline, &showtabline])
  KeepingTabs name
  call assert_match('already used', execute('KeepingTabs name'))
  KeepingTabs
  KeepingTabs name
  set tabline= showtabline=1
  call s:set('enabled', 0)
  call s:set('enabled', 1)
  KeepingTabs
  set tabline= showtabline=1
  call s:set('name', 0)
  call s:set('name', 1)
  call assert_match('^ \+one\.c$', s:screen())
  call assert_equal('', maparg('3', 'n'))
  call assert_equal(0, keepingtabs#problems_shown())
  tabnew two.c
  call setline(1, 'x')
  call assert_match('^ one\.c  + two\.c \+two\.c$', s:screen())
  tabonly!
  KeepingTabs name
  call assert_equal(['', 1], [&tabline, &showtabline])
  KeepingTabs name
  KeepingTabs
  call assert_match('^ 1 one\.c | 2 two\.c\* \+two\.c$', s:screen())
  call assert_equal(1, keepingtabs#problems_shown())
  " One file: only the name.
  call s:open(['one.c'])
  call s:set('always', 0)
  call assert_match('^ \+one\.c$', s:screen())
  call assert_equal(0, keepingtabs#problems_shown())
  call s:reset()
  call s:set('enabled', 0)
  set tabline=mine showtabline=1
  call s:reset()
endfunction

function! Test_tuner() abort
  let help = join(readfile(s:root . '/doc/keepingtabs.txt'), "\n")
  for option in g:tuner_registry['vim-keeping-tabs'].options
    call assert_match('\*g:' . option.name . '\*', help)
  endfor
endfunction

function! Test_show() abort
  call s:open(['a7.txt', 'b7.txt'])
  call s:set('always', 0)
  call assert_equal(2, &showtabline)
  bwipeout b7.txt
  call assert_equal(0, &showtabline)
  badd b7.txt
  call assert_equal(2, &showtabline)
  " A menu that hides the line is left alone.
  set showtabline=0
  badd c7.txt
  call assert_equal(0, &showtabline)
  set showtabline=2
  KeepingTabs
  call assert_equal(['mine', 1], [&tabline, &showtabline])
  KeepingTabs
  call assert_equal(['%!keepingtabs#line()', 2], [&tabline, &showtabline])
  call s:reset()
  let names = filter(map(copy(g:tuner_registry['vim-keeping-tabs'].options), 'get(v:val, "on_change", "")'), 'v:val !=# ""')
  call assert_equal(repeat(['keepingtabs#refresh'], 16), names)
endfunction

" :Tuner hides the line, then sets 'showtabline' as it was before.
function! Test_menu() abort
  call s:open(['a9.txt', 'b9.txt'])
  for [before, enabled, after] in [[2, 0, 1], [1, 1, 2]]
    set showtabline=0
    call s:set('enabled', enabled)
    call assert_equal(0, &showtabline)
    let &showtabline = before
    " Vim does not do it during its startup.
    doautocmd OptionSet showtabline
    call assert_equal([enabled ? '%!keepingtabs#line()' : 'mine', after], [&tabline, &showtabline])
  endfor
  " Without a menu: at the next move.
  call s:set('always', 0)
  bwipeout b9.txt
  call assert_equal(0, &showtabline)
  call s:set('always', 1)
  doautocmd CursorMoved
  call assert_equal(2, &showtabline)
  " Another plugin took the line in the meantime.
  set showtabline=0
  call s:set('enabled', 0)
  set tabline=other showtabline=2
  doautocmd OptionSet showtabline
  call assert_equal(['other', 2], [&tabline, &showtabline])
  set tabline=mine showtabline=1
  call s:reset()
  call assert_equal(['%!keepingtabs#line()', 2], [&tabline, &showtabline])
endfunction

function! Test_digits() abort
  call s:open(map(range(1, 12), '"d" . v:val . ".txt"'))
  call s:set('delay', 50)
  " test/run.sh gives a CTRL-D to Vim: not a key that follows the digit.
  while getchar(1)
    call getchar(0)
  endwhile
  for number in ['3', '12', '10', '1']
    " Not feedkeys(..., 'x') for all of it: an <Esc> would follow the digit.
    " A command first, or v:count is still the one of another test.
    execute "normal! \<Esc>"
    call feedkeys(number[1 :], 'n')
    call assert_equal(":\<C-u>call keepingtabs#go(" . number . ")\<CR>", keepingtabs#digit(number[0]))
  endfor
  " Counts work as usual.
  call setline(1, range(1, 40))
  call feedkeys('12G', 'tx')
  call assert_equal([12, 'd1.txt'], [line('.'), bufname('%')])
  call feedkeys('3dd', 'tx')
  call assert_equal(['15', 37], [getline('.'), line('$')])
  call feedkeys('2d3d', 'tx')
  call assert_equal(['21', 31], [getline('.'), line('$')])
  call feedkeys('gg30j', 'tx')
  call assert_equal([31, 'd1.txt'], [line('.'), bufname('%')])
  " In Insert mode, a digit is a digit.
  call feedkeys("ggO2\<Esc>", 'tx')
  call assert_equal(['2', 'd1.txt'], [getline(1), bufname('%')])
  " No such tab: a count at once.
  call s:set('delay', 5000)
  let start = reltime()
  call feedkeys('99k', 'tx')
  call assert_true(reltimefloat(reltime(start)) < 2)
  call s:set('keys', 0)
  call assert_equal('', maparg('3', 'n'))
  " The mapping of the user stays.
  nnoremap 3 :let g:three = 1<CR>
  call s:set('keys', 1)
  call assert_match('three', maparg('3', 'n'))
  call assert_match('digit(4)', maparg('4', 'n'))
  call s:set('enabled', 0)
  call assert_equal('', maparg('4', 'n'))
  call assert_match('three', maparg('3', 'n'))
  nunmap 3
  call s:reset()
endfunction

function! Test_mouse() abort
  set mouse=
  call s:reset()
  call assert_equal('n', &mouse)
  call assert_match('click', maparg('<LeftMouse>', 'n'))
  call s:set('click', 0)
  call assert_equal(['', ''], [&mouse, maparg('<LeftMouse>', 'n')])
  " The key of a click on each tab, with the functions of recent versions.
  call s:open(['a8.txt', 'b8.txt'])
  call s:screen()
  for [column, name] in [[1, 'a8.txt'], [10, 'a8.txt'], [12, 'b8.txt'], [21, 'b8.txt'], [22, '']]
    call assert_equal(name, bufname(keepingtabs#at(column) ? keepingtabs#at(column) : 9999), column)
  endfor
  call s:open(map(range(1, 30), '"m" . v:val . ".txt"'))
  KeepingTabs 15
  let line = s:screen()
  let left = matchstr(line, '^ <\zs\d\+')
  let right = matchstr(line, '\d\+\ze>$')
  call assert_equal('m' . left . '.txt', bufname(keepingtabs#at(2)))
  call assert_equal('m' . (31 - right) . '.txt', bufname(keepingtabs#at(strlen(line))))
  set mouse=a
  call s:reset()
  call assert_equal('a', &mouse)
  call s:set('enabled', 0)
  call assert_equal('a', &mouse)
  set mouse=
  call s:reset()
endfunction

function! Test_cross() abort
  call s:open(['x1.txt', 'x2.txt', 'x3.txt'])
  let [first, second, third] = s:order
  call s:set('cross', 1)
  call assert_equal(' 1 x1.txt x | 2 x2.txt x | 3 x3.txt x', s:screen())
  " The cross and the space after it close, the rest shows.
  call keepingtabs#clicked(second)
  call assert_equal('x2.txt', bufname('%'))
  call keepingtabs#clicked(-first)
  call assert_equal(' 1 x2.txt x | 2 x3.txt x', s:screen())
  call assert_equal('x2.txt', bufname('%'))
  " Changes: ask first, for a tab that is not the current one too.
  call setline(1, 'x')
  call keepingtabs#show(third)
  call feedkeys("\<Esc>", 't')
  call keepingtabs#clicked(-second)
  call assert_equal(1, buflisted(second))
  " The end of the click is not an answer.
  call feedkeys("\<LeftRelease>w", 't')
  call keepingtabs#clicked(-second)
  call assert_equal([['x'], 'x3.txt'], [readfile('x2.txt'), bufname('%')])
  call assert_equal(' 1 x3.txt x', s:screen())
  call delete('x2.txt')
  call setline(1, 'x')
  call feedkeys('x', 't')
  call keepingtabs#clicked(-third)
  call assert_equal(' 1 [No Name] x', s:screen())
  " Without the mouse, no cross.
  call s:set('click', 0)
  call assert_equal(' 1 [No Name]', s:screen())
  call s:reset()
endfunction

function! Test_colorscheme() abort
  for scheme in ['desert', 'default']
    execute 'colorscheme' scheme
    call assert_match('links to TabLineSel', execute('highlight KeepingTabsActive'), scheme)
    let back = synIDattr(synIDtrans(hlID('TabLine')), 'reverse', 'cterm') ==# '1' ? 'fg' : 'bg'
    call assert_equal(synIDattr(synIDtrans(hlID('TabLine')), back, 'cterm'),
          \ synIDattr(hlID('KeepingTabsErrorOther'), 'bg', 'cterm'), scheme)
    call assert_notequal(synIDattr(hlID('KeepingTabsErrorOther'), 'fg', 'cterm'),
          \ synIDattr(hlID('KeepingTabsErrorOther'), 'bg', 'cterm'), scheme)
  endfor
endfunction

" The French texts: README.fr.md, the help (same tags as in English), and the
" descriptions of the options shown by vim-tuner.
function! Test_french() abort
  let tags = {}
  for ext in ['txt', 'frx']
    let tags[ext] = []
    let file = glob(s:root . '/doc/*.' . ext)
    for line in readfile(file)
      call assert_true(strdisplaywidth(line) <= 80, file . ': ' . line)
      call assert_notmatch('[^\x01-\x7e]', line, file)
      call substitute(line, '\%(^\|\s\)\*\zs[^* \t|]\+\ze\*\%(\s\|$\)', '\=add(tags[ext], submatch(0))', 'g')
    endfor
  endfor
  call assert_equal(uniq(sort(tags.txt)), uniq(sort(tags.frx)))
  call assert_true(filereadable(s:root . '/README.fr.md'))
  for spec in values(get(g:, 'tuner_registry', {}))
    for item in [spec] + get(spec, 'options', [])
      call assert_true(get(item, 'description_fr', '') !=# '', string(item))
      call assert_notmatch('[^\x01-\x7e]', get(item, 'description_fr', ''))
    endfor
  endfor
endfunction

function! Test_ascii() abort
  for file in split(glob(s:root . '/{plugin,autoload,doc,test}/*.{vim,txt,sh}'), "\n")
        \ + [s:root . '/README.md']
    call assert_equal([], filter(readfile(file), 'v:val =~# "[^\\x01-\\x7e]"'), file)
  endfor
endfunction

let s:failed = 0
for s:name in ['Test_line', 'Test_names', 'Test_many', 'Test_problems', 'Test_special',
      \ 'Test_moves', 'Test_close', 'Test_new', 'Test_hidden', 'Test_quit', 'Test_focus', 'Test_up',
      \ 'Test_parts', 'Test_name', 'Test_name_alone', 'Test_tuner', 'Test_show', 'Test_menu', 'Test_digits',
      \ 'Test_mouse', 'Test_cross', 'Test_colorscheme', 'Test_french', 'Test_ascii']
  let v:errors = []
  try
    call call(s:name, [])
  catch
    call add(v:errors, v:exception . ' @ ' . v:throwpoint)
  endtry
  if empty(v:errors)
    call add(s:results, 'ok   ' . s:name)
  else
    let s:failed += 1
    call add(s:results, 'FAIL ' . s:name)
    call extend(s:results, map(copy(v:errors), '"     " . v:val'))
  endif
endfor
call add(s:results, printf('%s -- Vim %d.%d', s:failed ? 'FAILED' : 'PASSED',
      \ v:version / 100, v:version % 100))
if $KEEPINGTABS_TEST_OUT !=# ''
  call writefile(s:results, $KEEPINGTABS_TEST_OUT)
endif
if s:failed
  cquit!
endif
qall!
