" autoload/keepingtabs.vim - build the line of the tabs, and move between them
"
" A tab is a listed buffer. 'tabline' calls keepingtabs#line() each time Vim
" draws it; s:update() asks for that when something changed that Vim does not
" watch: a buffer added in the background, new errors...

let s:save_cpo = &cpo
set cpo&vim

let s:on = 0
let s:saved = {}
" The value the plugin gave to 'showtabline'. Another one means that a menu
" hides the line for a while: leave it.
let s:showtabline = -1
" ['tabline', value for 'showtabline'] once the menu is closed.
let s:waiting = ['', 1]
" The last file entered: its tab stays selected in a help or explorer window.
let s:current = 0
" The one before: a tool may open a window, then make it something else.
let s:previous = 0
" Index of the first tab shown, when there are too many.
let s:first = 0
let s:last = ''
let s:broken = {}
" Where the tabs are in the line: [first column, last column, buffer], and the
" crosses: -buffer.
let s:spans = []
" The keys mapped by the plugin, and if it added "n" to 'mouse'.
let s:mapped = []
let s:mouse = 0
" The abbreviations of the command line, and if the plugin set 'hidden'.
let s:abbreviated = []
let s:hidden = 0
" 1 while the keys go to the tabs, and what went wrong there.
let s:focus = 0
let s:message = ''
" The click that keepingtabs#locate() has to read again.
let s:click = ''

function! s:opt(name, default) abort
  let value = get(g:, 'keepingtabs_' . a:name, a:default)
  return type(value) == type(a:default) ? value : a:default
endfunction

function! s:error(text) abort
  if s:focus
    let s:message = a:text
    return
  endif
  echohl WarningMsg
  echo 'KeepingTabs: ' . a:text
  echohl None
endfunction

" ------------------------------------------------------------------ colors

" The [text, background] colors of a group, as they are seen.
function! s:colors(group, mode) abort
  let id = synIDtrans(hlID(a:group))
  let mark = a:mode ==# 'gui' ? '#' : ''
  let colors = [synIDattr(id, 'fg' . mark, a:mode), synIDattr(id, 'bg' . mark, a:mode)]
  call map(colors, 'v:val =~# "^\\%(\\d\\+\\|#\\x\\{6}\\)$" ? v:val : ""')
  return synIDattr(id, 'reverse', a:mode) ==# '1' ? reverse(colors) : colors
endfunction

" The tabs have the standard groups. The errors and warnings are written on
" them in the color of the errors and warnings of the color scheme.
function! s:highlights() abort
  highlight default link KeepingTabsActive TabLineSel
  highlight default link KeepingTabsOther  TabLine
  highlight default link KeepingTabsFill   TabLineFill
  highlight default link KeepingTabsMore   TabLine
  highlight default link KeepingTabsName   Search
  highlight default link KeepingTabsFocus  IncSearch
  for [name, source] in [['Error', 'ErrorMsg'], ['Warning', 'WarningMsg']]
    for [suffix, base] in [['Active', 'TabLineSel'], ['Other', 'TabLine']]
      let line = 'highlight default KeepingTabs' . name . suffix . ' term=bold cterm=bold gui=bold'
      for mode in ['cterm', 'gui']
        let [text, back] = s:colors(source, mode)
        let under = s:colors(base, mode)[1]
        " White on red: the color of the error is the red.
        let color = name ==# 'Error' && back !=# '' ? back : text
        let color = color ==# under ? text : color
        let line .= color ==# '' ? '' : ' ' . mode . 'fg=' . color
        let line .= under ==# '' ? '' : ' ' . mode . 'bg=' . under
      endfor
      execute line
    endfor
  endfor
endfunction

" --------------------------------------------------------------- on and off

" The name at the right, unless another plugin (vim-name-drop) shows it.
function! s:name_wanted() abort
  let parts = get(g:, 'keepingtabs_parts', {})
  return s:opt('name', 1) && !(type(parts) == type({}) && has_key(parts, 'name'))
endfunction

" The plugin has something to show. For the name only, it does not take the
" place of a 'tabline' of the user.
function! s:needed() abort
  return s:opt('enabled', 1)
        \ || (s:name_wanted() && (s:on ? s:saved.tabline : &tabline) ==# '')
endfunction

function! keepingtabs#start() abort
  if s:needed()
    call s:enable(1)
  endif
endfunction

function! s:enable(force) abort
  if !s:on
    " 0 from a menu that hides the line, see s:put(), is not the real value.
    let hidden = &showtabline == 0 && !a:force
    let s:saved = {'tabline': &tabline,
          \ 'showtabline': hidden ? (&tabline ==# '' ? 1 : 2) : &showtabline}
    let s:on = 1
  endif
  let s:broken = {}
  call s:highlights()
  augroup keepingtabs
    autocmd!
    autocmd BufEnter,BufWinEnter,WinEnter * call s:enter()
    autocmd BufAdd,BufFilePost,BufWritePost,VimResized * call s:update(0)
    " The buffer is still there during these events.
    autocmd BufDelete,BufWipeout * call s:update(str2nr(expand('<abuf>')))
    " ":highlight clear" in a color scheme removes the default groups.
    autocmd ColorScheme * call s:highlights()
    autocmd OptionSet buftype,buflisted call s:update(0)
    autocmd User LspkitDiagnostics,EyeConChanged call s:update(0)
    if exists('##DirChanged')
      autocmd DirChanged * call s:update(0)
    endif
  augroup END
  call s:unmap()
  if s:opt('enabled', 1)
    call s:map()
  endif
  let &tabline = '%!keepingtabs#line()'
  let s:showtabline = s:wanted(0)
  call s:put(s:showtabline, a:force)
  call s:enter()
endfunction

function! s:disable(force) abort
  if s:on
    let s:on = 0
    autocmd! keepingtabs
    call s:unmap()
    let &tabline = s:saved.tabline
    call s:put(s:saved.showtabline, a:force)
  endif
endfunction

" Set 'showtabline'. A menu such as :Tuner sets it to 0 to hide the line, then
" sets it as it was when it closes: unless {force}, wait for that.
function! s:put(value, force) abort
  augroup keepingtabs_wait
    autocmd!
    if &showtabline == 0 && a:value != 0 && !a:force
      let s:waiting = [&tabline, a:value]
      autocmd OptionSet showtabline call s:put_now()
      autocmd CursorMoved,CursorMovedI,CursorHold * call s:put_now()
    else
      let &showtabline = a:value
    endif
  augroup END
endfunction

function! s:put_now() abort
  autocmd! keepingtabs_wait
  " Not when another plugin has taken the line since.
  if &tabline ==# s:waiting[0]
    let &showtabline = s:waiting[1]
  endif
endfunction

" Take the options and g:keepingtabs_parts into account again.
function! keepingtabs#refresh(...) abort
  call s:refresh(0)
endfunction

function! s:refresh(force) abort
  if s:needed()
    call s:enable(a:force)
    call keepingtabs#redraw()
  else
    call s:disable(a:force)
  endif
  " vim-lspkit shows its errors there when the tabs do not.
  if get(g:, 'loaded_statusquo', 0)
    call statusquo#redraw()
  endif
endfunction

" For the plugins that show something at the right of the line.
function! keepingtabs#redraw() abort
  if s:on && &tabline ==# '%!keepingtabs#line()'
    " Vim 8.0 has no command to draw this line again.
    let &tabline = &tabline
  endif
endfunction

function! s:tabs_wanted(gone) abort
  return s:opt('enabled', 1)
        \ && (s:opt('always', 1) || len(keepingtabs#files(a:gone)) > 1 || tabpagenr('$') > 1)
endfunction

" The value for 'showtabline'.
function! s:wanted(gone) abort
  return s:tabs_wanted(a:gone) || s:name_wanted() ? 2 : 0
endfunction

" 1 when the tabs show the errors of vim-lspkit.
function! keepingtabs#problems_shown() abort
  return s:on && &tabline ==# '%!keepingtabs#line()' && s:opt('problems', 1)
        \ && get(g:, 'keepingtabs_source', '') ==# '' && s:tabs_wanted(0)
endfunction

function! s:enter() abort
  let buffer = bufnr('%')
  if buffer != s:current && s:is_file(buffer)
    let s:previous = s:active()
    let s:current = buffer
  endif
  call s:update(0)
endfunction

" The buffer whose tab is selected, 0: none.
function! s:active() abort
  return s:is_file(s:current) ? s:current : s:is_file(s:previous) ? s:previous : 0
endfunction

function! s:update(gone) abort
  if &showtabline == s:showtabline
    let wanted = s:wanted(a:gone)
    if wanted != &showtabline
      let &showtabline = wanted
      let s:showtabline = wanted
    endif
  endif
  " keepingtabs#line() changes s:last.
  let before = s:last
  if a:gone || keepingtabs#line() !=# before
    call keepingtabs#redraw()
  endif
endfunction

" --------------------------------------------------------------------- tabs

function! s:is_file(buffer) abort
  return buflisted(a:buffer)
        \ && index(['help', 'quickfix', 'nofile'], getbufvar(a:buffer, '&buftype')) < 0
endfunction

" The numbers of the buffers that have a tab, in order; not the buffer {1}.
function! keepingtabs#files(...) abort
  let gone = a:0 ? a:1 : 0
  return filter(range(1, bufnr('$')), 'v:val != gone && s:is_file(v:val)')
endfunction

" [errors, warnings] of a buffer.
function! s:problems(buffer) abort
  if !s:opt('problems', 1)
    return [0, 0]
  endif
  let source = get(g:, 'keepingtabs_source', '')
  if type(source) != type('') || source ==# ''
    let source = get(g:, 'loaded_lspkit', 0) ? 'lspkit#diag#count' : ''
  endif
  if source ==# '' || has_key(s:broken, source)
    return [0, 0]
  endif
  try
    let found = call(source, [a:buffer])
    return [found[0] + 0, found[1] + 0]
  catch
    " Not at each redraw: until the next keepingtabs#refresh().
    let s:broken[source] = v:exception
    return [0, 0]
  endtry
endfunction

" The name of each buffer. Files with the same name have their folder too, as
" many as needed: {number: name}.
function! s:names(files) abort
  let names = {}
  let paths = {}
  for nr in a:files
    let name = bufname(nr)
    let names[nr] = name ==# '' ? '[No Name]' : fnamemodify(name, ':t')
    let names[nr] = names[nr] ==# '' ? name : names[nr]
    if name !=# ''
      let paths[nr] = split(fnamemodify(name, ':p'), '[/\\]')
    endif
  endfor
  for depth in range(2, 6)
    let same = {}
    for nr in keys(paths)
      let same[names[nr]] = get(same, names[nr], 0) + 1
    endfor
    let changed = 0
    for nr in keys(paths)
      if same[names[nr]] > 1 && len(paths[nr]) >= depth
        let names[nr] = join(paths[nr][-depth :], '/')
        let changed = 1
      endif
    endfor
    if !changed
      break
    endif
  endfor
  return names
endfunction

function! s:width(text) abort
  return a:text =~# '[^\x20-\x7e]' ? strdisplaywidth(a:text) : strlen(a:text)
endfunction

" The end of {text} matters more: it has the extension.
function! s:cut(text, limit) abort
  let text = a:text
  if a:limit <= 0 || s:width(text) <= a:limit
    return text
  endif
  while text !=# '' && s:width(text) > a:limit - 2
    let text = substitute(text, '^.', '', '')
  endwhile
  return '..' . text
endfunction

" {'text', 'errors', 'warnings', 'width', 'active'} for each tab.
function! s:tabs() abort
  let files = keepingtabs#files()
  let names = s:names(files)
  let icons = s:opt('icon', 1) && get(g:, 'loaded_eyecon', 0)
  let limit = s:opt('length', 30)
  let active = s:active()
  let cross = s:opt('cross', 1) && s:opt('click', 1) && has('mouse')
  let tabs = []
  let i = 0
  for nr in files
    let i += 1
    let icon = icons ? eyecon#buffer(nr) : ''
    let [errors, warnings] = s:problems(nr)
    let tab = {'buffer': nr, 'active': nr == active,
          \ 'text': (s:opt('numbers', 1) ? i . ' ' : '') . (icon ==# '' ? '' : icon . ' ')
          \   . s:cut(strtrans(names[nr]), limit) . (getbufvar(nr, '&modified') ? '*' : ''),
          \ 'errors': errors ? ' E' . errors : '', 'warnings': warnings ? ' W' . warnings : ''}
    let tab.cross = cross ? ' x' : ''
    let tab.width = s:width(tab.text . tab.errors . tab.warnings . tab.cross) + 2
    call add(tabs, tab)
  endfor
  return tabs
endfunction

function! s:escape(text) abort
  return substitute(a:text, '%', '%%', 'g')
endfunction

" The name of the current file, for the right of the line. In the help, an
" explorer or another tool, the last file; '' when there is none.
function! keepingtabs#name() abort
  let buffer = s:is_file(bufnr('%')) ? bufnr('%') : s:active()
  if !buffer
    return ''
  endif
  let name = bufname(buffer)
  let kind = s:opt('name_path', 'name')
  if name ==# ''
    let text = '[No Name]'
  elseif kind ==# 'relative'
    let text = fnamemodify(name, ':~:.')
  elseif kind ==# 'full'
    let text = fnamemodify(name, ':p:~')
  elseif kind ==# 'parent'
    let text = join(split(fnamemodify(name, ':p'), '[/\\]')[-2 :], '/')
  else
    let text = fnamemodify(name, ':t')
  endif
  let icon = s:opt('icon', 1) && get(g:, 'loaded_eyecon', 0) ? eyecon#buffer(buffer) : ''
  let icon .= icon ==# '' ? '' : ' '
  " Not more than half of the screen, with a space on each side.
  let room = &columns / 2 - 2
  if s:width(icon) + 8 > room
    let icon = ''
  endif
  let length = s:opt('name_length', 40)
  let limit = max([4, min([length > 0 ? length : room, room - s:width(icon)])])
  return icon . s:cut(strtrans(text ==# '' ? name : text), limit)
endfunction

" The tab pages of Vim, when the tabs of the files are off.
function! s:pages() abort
  let line = ''
  for page in tabpagenr('$') > 1 ? range(1, min([tabpagenr('$'), 25])) : []
    let buffers = tabpagebuflist(page)
    let name = fnamemodify(bufname(buffers[tabpagewinnr(page) - 1]), ':t')
    let changed = len(filter(copy(buffers), 'getbufvar(v:val, "&modified")'))
    let line .= (page == tabpagenr() ? '%#TabLineSel#' : '%#TabLine#') . '%' . page . 'T '
          \ . (changed ? '+ ' : '') . s:escape(name ==# '' ? '[No Name]' : strtrans(name)) . ' '
  endfor
  return line
endfunction

" The right of the line: the parts of other plugins, the name, then the
" number of the tab page if {pages}.
function! s:right(pages) abort
  let line = ''
  let width = 0
  let parts = get(g:, 'keepingtabs_parts', {})
  for name in type(parts) == type({}) ? sort(keys(parts))[0 : 7] : []
    let part = parts[name]
    if type(part) != type({}) || type(get(part, 'text', 0)) != type('') || has_key(s:broken, part.text)
      continue
    endif
    try
      let text = strtrans(call(part.text, []))
    catch
      let s:broken[part.text] = v:exception
      continue
    endtry
    if text !=# ''
      let group = matchstr(get(part, 'group', ''), '^\w\+$')
      let line .= '%#' . (group ==# '' ? 'KeepingTabsOther' : group) . '# ' . s:escape(text) . ' '
      let width += s:width(text) + 2
    endif
  endfor
  let name = s:name_wanted() ? keepingtabs#name() : ''
  if name !=# ''
    let line .= '%#KeepingTabsName# ' . s:escape(name) . ' '
    let width += s:width(name) + 2
  endif
  if a:pages && tabpagenr('$') > 1
    let text = ' tab ' . tabpagenr() . '/' . tabpagenr('$') . ' '
    let line .= '%#KeepingTabsMore#' . text
    let width += strlen(text)
  endif
  return [line, width]
endfunction

function! keepingtabs#errors() abort
  return copy(s:broken)
endfunction

" The value of 'tabline'.
function! keepingtabs#line() abort
  let shown = s:tabs_wanted(0)
  let [right, taken] = s:right(shown)
  if taken > &columns / 2
    let [right, taken] = ['', 0]
  endif
  if !shown
    let s:spans = []
    let s:last = '%<' . s:pages() . '%#KeepingTabsFill#%T%=' . right
    return s:last
  endif
  let tabs = s:tabs()
  let room = &columns - taken
  let mark = s:opt('separator', '|')
  let gap = s:width(mark)
  let active = index(map(copy(tabs), 'v:val.active'), 1)
  let count_ = len(tabs)

  " Which tabs: all of them, or those around the active one. "<3" and "4>"
  " tell how many are left out.
  let first = 0
  let last = count_ - 1
  if s:total(tabs, 0, last, gap) > room
    let room -= 2 * (strlen(count_) + 3)
    let first = max([0, min([s:first, count_ - 1])])
    if active >= 0 && active < first
      let first = active
    endif
    while active > first && s:total(tabs, first, active, gap) > room
      let first += 1
    endwhile
    let last = max([first, active])
    while last < count_ - 1 && s:total(tabs, first, last + 1, gap) <= room
      let last += 1
    endwhile
    while first > 0 && s:total(tabs, first - 1, last, gap) <= room
      let first -= 1
    endwhile
  endif
  let s:first = first

  let line = first > 0 ? '%#KeepingTabsMore# <' . first . ' ' : ''
  let s:spans = first > 0 ? [[1, strlen(first) + 3, tabs[first - 1].buffer]] : []
  let column = first > 0 ? strlen(first) + 4 : 1
  " Vim 8.0 accepts 80 items: without colors for the errors past a limit.
  let items = 0
  for i in range(first, last)
    let tab = tabs[i]
    let group = tab.active ? 'Active' : 'Other'
    if i > first
      let line .= '%#KeepingTabsOther#' . s:escape(mark)
      let column += gap
    endif
    let text = tab.text
    if tab.width > room
      " Only on a very narrow screen: the name matters more.
      let text = s:cut(text, max([room - 2, 3]))
      let [tab.errors, tab.warnings, tab.cross] = ['', '', '']
      let tab.width = s:width(text) + 2
    endif
    let end = column + tab.width - 1
    if tab.cross !=# ''
      " The space after it too: it is a small target.
      call add(s:spans, [end - 1, end, -tab.buffer])
    endif
    call add(s:spans, [column, end, tab.buffer])
    let column += tab.width
    let group = tab.active && s:focus ? 'Focus' : group
    let line .= '%#KeepingTabs' . group . '# ' . s:escape(text)
    let items += 6
    for [text, name] in [[tab.errors, 'Error'], [tab.warnings, 'Warning']]
      if text !=# ''
        let line .= (items < 60 && group !=# 'Focus' ? '%#KeepingTabs' . name . group . '#' : '') . text
      endif
    endfor
    let line .= '%#KeepingTabs' . group . '#' . tab.cross . ' '
  endfor
  if last < count_ - 1
    let more = ' ' . (count_ - 1 - last) . '> '
    let line .= '%#KeepingTabsMore#' . more
    call add(s:spans, [column, column + strlen(more) - 1, tabs[last + 1].buffer])
  endif
  let s:last = line . '%#KeepingTabsFill#%=' . right
  return s:last
endfunction

function! s:total(tabs, first, last, gap) abort
  let total = (a:last - a:first) * a:gap
  for tab in a:last < a:first ? [] : a:tabs[a:first : a:last]
    let total += tab.width
  endfor
  return total
endfunction

" ---------------------------------------------------------- mouse and digits

function! s:map() abort
  let maps = {}
  if s:opt('click', 1) && has('mouse')
    for key in ['LeftMouse', '2-LeftMouse', '3-LeftMouse', '4-LeftMouse']
      let maps['<' . key . '>'] = 'keepingtabs#click("\<lt>' . key . '>")'
    endfor
    if &mouse !~# '[an]'
      set mouse+=n
      let s:mouse = 1
    endif
  endif
  if s:opt('keys', 1)
    for digit in range(1, 9)
      let maps[digit] = 'keepingtabs#digit(' . digit . ')'
    endfor
  endif
  if s:opt('focus', 1)
    for key in ['<Up>', 'k', '<C-k>']
      let maps['<C-w>' . key] = 'keepingtabs#up("\<lt>C-w>' . substitute(key, '<', '\\<lt>', '') . '")'
    endfor
  endif
  if s:opt('hidden', 1) && !&hidden
    set hidden
    let s:hidden = 1
  endif
  if s:opt('quit', 1)
    for [key, command] in items({'q': 'quit', 'quit': 'quit', 'wq': 'wq', 'x': 'x', 'xit': 'x'})
      if maparg(key, 'c', 1) ==# ''
        execute 'cnoreabbrev <expr> ' . key . ' keepingtabs#abbreviation(' . string(key) . ', ' . string(command) . ')'
        call add(s:abbreviated, key)
      endif
    endfor
  endif
  for [key, call] in items(maps)
    " The mappings of the user stay.
    if maparg(key, 'n') ==# ''
      execute 'nnoremap <silent> <expr> ' . key . ' ' . call
      call add(s:mapped, key)
    endif
  endfor
endfunction

function! s:unmap() abort
  for key in s:mapped
    if maparg(key, 'n') =~# '^keepingtabs#'
      execute 'silent! nunmap ' . key
    endif
  endfor
  let s:mapped = []
  for key in s:abbreviated
    if maparg(key, 'c', 1) =~# '^keepingtabs#'
      execute 'silent! cunabbrev ' . key
    endif
  endfor
  let s:abbreviated = []
  if s:hidden
    set nohidden
    let s:hidden = 0
  endif
  if s:mouse
    set mouse-=n
    let s:mouse = 0
  endif
endfunction

" The next key when it was already typed: 0 when there is none, -1 when it is
" not a character.
function! s:peek() abort
  let key = getchar(1)
  return type(key) == type(0) ? key : -1
endfunction

" A digit typed in Normal mode: the keys to run. The number of a tab when
" nothing comes after it, else a count, as usual.
function! keepingtabs#digit(digit) abort
  let keys = '' . a:digit
  if v:count > 0 || getcmdwintype() !=# ''
    return keys
  endif
  let tabs = len(keepingtabs#files())
  let start = reltime()
  while str2nr(keys) <= tabs
    let next = s:peek()
    if next >= 48 && next <= 57
      let keys .= nr2char(getchar())
      let start = reltime()
    elseif next != 0
      return keys
    elseif reltimefloat(reltime(start)) * 1000 >= s:opt('delay', 400)
      return ":\<C-u>call keepingtabs#go(" . keys . ")\<CR>"
    else
      sleep 10m
    endif
  endwhile
  return keys
endfunction

function! s:shown() abort
  return s:on && &tabline ==# '%!keepingtabs#line()' && getcmdwintype() ==# '' && s:tabs_wanted(0)
        \ && (&showtabline == 2 || (&showtabline == 1 && tabpagenr('$') > 1))
endfunction

" A click in Normal mode: the keys to run, {key} itself outside of the tabs.
function! keepingtabs#click(key) abort
  if !s:shown()
    return a:key
  endif
  if exists('*getmousepos')
    let place = getmousepos()
    if place.screenrow != 1
      return a:key
    endif
    let buffer = s:clicked(s:spans, place.screencol)
    return buffer ? ":\<C-u>call keepingtabs#clicked(" . buffer . ")\<CR>" : ''
  endif
  " Older versions of Vim only tell the place in a window. For the line of the
  " tabs they give column 1: look closer.
  call feedkeys(a:key, 'in')
  call getchar()
  let s:click = a:key
  return v:mouse_col > 1 ? a:key : ":\<C-u>call keepingtabs#locate()\<CR>"
endfunction

" The buffer of the tab at {column} of the screen, 0: none.
function! keepingtabs#at(column) abort
  return abs(s:clicked(s:spans, a:column))
endfunction

" A click on a tab, or on its cross: -buffer.
function! keepingtabs#clicked(buffer) abort
  if a:buffer > 0
    call keepingtabs#show(a:buffer)
  else
    call s:close_asked(-a:buffer)
  endif
endfunction

function! s:clicked(spans, column) abort
  for [first, last, buffer] in a:spans
    if a:column >= first && a:column <= last
      return buffer
    endif
  endfor
  return 0
endfunction

" Without getmousepos(): read the click again while an empty window covers the
" whole screen, in a tab page that is never drawn.
function! keepingtabs#locate() abort
  let [lazy, show] = [&lazyredraw, &showtabline]
  " One more tab page changes the line.
  let spans = copy(s:spans)
  set lazyredraw
  noautocmd tabnew
  try
    setlocal buftype=nofile bufhidden=wipe nobuflisted noswapfile nowrap nolist
    setlocal nonumber norelativenumber foldcolumn=0 signcolumn=no
    call setline(1, repeat([repeat(' ', &columns)], 2))
    let &showtabline = 0
    call feedkeys(s:click, 'in')
    call getchar()
    let [line, column] = [v:mouse_lnum, v:mouse_col]
  finally
    let &showtabline = show
    noautocmd tabclose!
    let &lazyredraw = lazy
  endtry
  if line != 1
    call feedkeys(s:click, 'in')
  elseif s:clicked(spans, column)
    call keepingtabs#clicked(s:clicked(spans, column))
  endif
endfunction

" -------------------------------------------------------------------- moves

" :KeepingTabs [next|previous|new [file]|close [N]|focus|quit|wq|x|name|N]
function! keepingtabs#command(bang, ...) abort
  let what = a:0 ? substitute(a:1, '!$', '', '') : ''
  " ":q!" becomes ":KeepingTabs quit!".
  let bang = a:bang || (a:0 && a:1 =~# '!$')
  let number = a:0 > 1 ? str2nr(a:2) : 0
  if what ==# ''
    let g:keepingtabs_enabled = !s:opt('enabled', 1)
    call s:refresh(1)
  elseif what ==# 'name'
    let g:keepingtabs_name = !s:opt('name', 1)
    call s:refresh(1)
    if get(g:, 'loaded_namedrop', 0)
      call s:error('vim-name-drop shows the name: use :NameDrop, or remove it')
    elseif g:keepingtabs_name && !s:on
      call s:error("'tabline' is already used, see :help keepingtabs-name")
    endif
  elseif what =~# '^\d\+$'
    call keepingtabs#go(str2nr(what))
  elseif what ==# 'next' || what ==# 'previous'
    call keepingtabs#move((what ==# 'next' ? 1 : -1) * max([1, number]))
  elseif what ==# 'close'
    call keepingtabs#close(number, bang)
  elseif what ==# 'new'
    call keepingtabs#new(join(a:000[1 :], ' '))
  elseif what ==# 'focus'
    call keepingtabs#focus()
  elseif what =~# '^\%(quit\|wq\|x\)$'
    call s:quit(what, bang)
  else
    call s:error('unknown command "' . what . '" (next, previous, new, close, focus, quit, name or a number)')
  endif
endfunction

" Go to a window that shows a file: not in the help nor in an explorer.
function! s:file_window() abort
  if s:is_file(bufnr('%')) || &buftype ==# ''
    return 1
  endif
  for nr in [winnr('#')] + range(1, winnr('$'))
    if nr > 0 && getbufvar(winbufnr(nr), '&buftype') ==# '' && !getwinvar(nr, '&previewwindow')
      execute nr . 'wincmd w'
      return 1
    endif
  endfor
  call s:error('no window with a file')
  return 0
endfunction

" Show a buffer in a window for files.
function! keepingtabs#show(buffer) abort
  if a:buffer == bufnr('%') || !s:file_window()
    return
  endif
  try
    execute 'buffer ' . a:buffer
  catch
    call s:error(substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', '')
          \ . (v:exception =~# ':E37:' ? ' -- or :set hidden' : ''))
  endtry
endfunction

" Show the file of tab {number}.
function! keepingtabs#go(number) abort
  let files = keepingtabs#files()
  if a:number < 1 || a:number > len(files)
    return s:error('no tab ' . a:number)
  endif
  call keepingtabs#show(files[a:number - 1])
endfunction

" Show the file {delta} tabs further; after the last one comes the first.
function! keepingtabs#move(delta) abort
  let files = keepingtabs#files()
  if !empty(files)
    let at = index(files, s:active())
    let target = (at < 0 ? 0 : at + a:delta) % len(files)
    call keepingtabs#show(files[target < 0 ? target + len(files) : target])
  endif
endfunction

" Close tab {number} (0: the current one). Its windows stay, with the file of
" the next tab. {force}: lose the changes.
function! keepingtabs#close(number, force) abort
  let files = keepingtabs#files()
  if a:number < 0 || a:number > len(files) || (a:number == 0 && !s:active())
    return s:error(a:number ? 'no tab ' . a:number : 'no file to close')
  endif
  let buffer = a:number ? files[a:number - 1] : s:active()
  if getbufvar(buffer, '&modified') && !a:force
    return s:error('the file has changes (:KeepingTabs! close to lose them)')
  endif
  let at = index(files, buffer)
  let other = len(files) == 1 ? 0 : files[at + 1 < len(files) ? at + 1 : at - 1]
  let origin = win_getid()
  try
    for window in win_findbuf(buffer)
      call win_gotoid(window)
      if other
        execute 'buffer! ' . other
      else
        enew!
        let other = bufnr('%')
      endif
    endfor
    call win_gotoid(origin)
    " An empty buffer without a name is used again by :enew.
    if other != buffer && buflisted(buffer)
      execute 'bdelete' . (a:force ? '!' : '') . ' ' . buffer
    endif
  catch
    call win_gotoid(origin)
    call s:error(substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', ''))
  endtry
endfunction

" Open {file} in a new tab, '' for an empty one.
function! keepingtabs#new(file) abort
  if !s:file_window()
    return
  endif
  try
    if a:file !=# ''
      execute 'edit ' . fnameescape(expand(a:file))
    elseif bufname('%') ==# '' && !&modified && line('$') == 1 && getline(1) ==# ''
      call s:error('this tab is already empty')
    else
      enew
    endif
  catch
    call s:failed()
  endtry
endfunction

" Show the last error of Vim, without the name of the command.
function! s:failed() abort
  call s:error(substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', ''))
endfunction

" ------------------------------------------------------------------ quitting

" What "q", "wq"... become when they are the whole command line.
function! keepingtabs#abbreviation(key, command) abort
  return getcmdtype() ==# ':' && getcmdline() ==# a:key && getcmdwintype() ==# ''
        \ ? 'KeepingTabs ' . a:command : a:key
endfunction

" The windows of this tab page that show a file.
function! s:file_windows() abort
  return filter(range(1, winnr('$')), 's:is_file(winbufnr(v:val)) && !getwinvar(v:val, "&previewwindow")')
endfunction

" ":quit", ":wq" or ":x" of Vim, but the last window with a file stays while
" there are other tabs: only the current one is closed.
function! s:quit(what, force) abort
  let bang = a:force ? '!' : ''
  let others = len(keepingtabs#files()) > 1
  try
    if a:what !=# 'quit' && &buftype ==# ''
      execute (a:what ==# 'x' ? 'update' : 'write') . bang
    endif
    if tabpagenr('$') == 1 && s:file_windows() == [winnr()]
      " With 'hidden', Vim would leave an explorer alone on the screen.
      if &modified && !a:force
        return s:error('the file has changes (:w to write them, :q! to lose them)')
      elseif others
        return keepingtabs#close(0, a:force)
      endif
    endif
    try
      execute 'quit' . bang
    catch /:E173:/
      " "1 more file to edit": not when its tab was closed.
      if others
        throw substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', '')
      endif
      execute 'quit' . bang
    endtry
  catch
    call s:failed()
  endtry
endfunction

" ------------------------------------------------------- keys in the tabs

" CTRL-W and Up: the keys to run. At the top, the next window is the tabs.
function! keepingtabs#up(keys) abort
  if v:count || !s:shown()
    return a:keys
  endif
  return ":\<C-u>call keepingtabs#window_up()\<CR>"
endfunction

function! keepingtabs#window_up() abort
  let window = winnr()
  wincmd k
  if winnr() == window
    call keepingtabs#focus()
  endif
endfunction

" What getchar() returns and is not a key: a click ends with a release.
let s:events = ["\<LeftRelease>", "\<LeftDrag>", "\<MouseMove>", "\<CursorHold>", "\<Ignore>",
      \ "\<FocusGained>", "\<FocusLost>"]

" The next key as text: 'a', "\<Up>"...
function! s:key() abort
  while 1
    let key = getchar()
    let text = type(key) == type(0) ? nr2char(key) : key
    if index(s:events, text) < 0
      return text
    endif
  endwhile
endfunction

" The keys go to the tabs, until <CR>, <Down> or <Esc>.
function! keepingtabs#focus() abort
  if !s:shown()
    return s:error('the tabs are not shown')
  endif
  if s:focus
    return
  endif
  let after = ''
  let s:focus = 1
  let s:message = ''
  try
    while 1
      call keepingtabs#redraw()
      redraw
      call s:hint(s:message !=# '' ? s:message
            \ : 'TABS  Left/Right: move  a: add  n: empty  x: close  Enter: back')
      let s:message = ''
      let key = s:key()
      if key ==# "\<Left>" || key ==# 'h' || key ==# "\<S-Tab>"
        call keepingtabs#move(-1)
      elseif key ==# "\<Right>" || key ==# 'l' || key ==# "\<Tab>"
        call keepingtabs#move(1)
      elseif key ==# "\<Home>" || key ==# "\<End>"
        call keepingtabs#go(key ==# "\<Home>" ? 1 : len(keepingtabs#files()))
      elseif key =~# '^[1-9]$'
        call keepingtabs#go(str2nr(key))
      elseif key ==# 'a' || key ==# '+'
        redraw
        echo ''
        let file = input('New tab, file: ', '', 'file')
        if file !=# ''
          call keepingtabs#new(file)
        endif
      elseif key ==# 'n'
        call keepingtabs#new('')
      elseif key ==# 'x' || key ==# 'd' || key ==# "\<Del>"
        call s:close_asked(s:active())
      elseif key ==# "\<CR>" || key ==# "\<Down>" || key ==# 'j'
        call s:file_window()
        break
      elseif key ==# "\<Esc>" || key ==# 'q' || key ==# "\<C-c>"
        break
      elseif key ==# "\<C-w>"
        " CTRL-W and Down goes back too.
        if index(["\<Up>", 'k', "\<C-k>"], s:key()) < 0
          break
        endif
      elseif key ==# ':' || index(["\<LeftMouse>", "\<2-LeftMouse>"], key) >= 0
        let after = key
        break
      endif
    endwhile
  catch /^Vim:Interrupt$/
  finally
    let s:focus = 0
    call keepingtabs#redraw()
    redraw
    echo ''
  endtry
  if s:message !=# ''
    call s:error(s:message)
  elseif after !=# ''
    call feedkeys(after, 't')
  endif
endfunction

" One line at the bottom, never longer than the screen.
function! s:hint(text) abort
  echohl ModeMsg
  echo strpart(a:text, 0, &columns - 12)
  echohl None
endfunction

" Close the tab of {buffer}; when it has changes, ask what to do with them.
function! s:close_asked(buffer) abort
  let number = index(keepingtabs#files(), a:buffer) + 1
  if !number || !getbufvar(a:buffer, '&modified')
    return keepingtabs#close(number, 0)
  endif
  let name = fnamemodify(bufname(a:buffer), ':t')
  redraw
  call s:hint(s:cut(name ==# '' ? '[No Name]' : strtrans(name), 20)
        \ . ' has changes: w write and close, x lose them, other key: keep')
  let key = s:key()
  redraw
  echo ''
  if key ==# 'x'
    call keepingtabs#close(number, 1)
  elseif key ==# 'w' && s:file_window()
    let shown = bufnr('%')
    try
      call keepingtabs#show(a:buffer)
      write
      if shown != a:buffer
        call keepingtabs#show(shown)
      endif
      call keepingtabs#close(number, 0)
    catch
      call s:failed()
    endtry
  endif
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
