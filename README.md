# vim-keeping-tabs

English | [French](README.fr.md)

**A tab for each open file**, at the top of the screen, with `*` when it is
modified and the number of its errors and warnings, and **the name of the
current one highlighted** at the top right. For every Vim from 8.0 on.

![the tabs](assets/demo.gif)

```
 1 brew.sh E2 W1 x | 2 coffee.lua* x | 3 notes.md x         coffee.lua
```

- **Files, not tab pages**: every file you open has its tab.
- **Same name, no doubt**: `src/main.c` and `test/main.c` show their folder.
- **Many files**: the tabs around the current one, and how many are left out on
  each side.
- **Click on a tab, or type its number**: `3` goes to tab 3, and `3dd` still
  deletes three lines.
- **A click on the `x`** of a tab closes it; it asks first if there are changes.
- **From the keyboard**: `CTRL-W` and `Up` goes to the tabs, where the arrows
  move, `a` adds a file and `x` closes one.
- **No need to save** before you go to another tab: the changes stay there.
- **`:q` closes one tab**, not Vim, and your windows stay as they are.
- **The name always in the same place**, whatever the windows below. It works
  without the tabs too.
- **Errors and warnings** from
  [vim-lspkit](https://github.com/Alexiisgrd/vim-lspkit) with nothing to set, or
  from any linter with a small function.
- **Works with** [vim-eye-con](https://github.com/Alexiisgrd/vim-eye-con) for
  the icons and [vim-tuner](https://github.com/Alexiisgrd/vim-tuner) for the
  options. None of these plugins is needed.
- **Plain ASCII**, in the colors of your color scheme.
- Tested on Vim 8.0.0000 and on Vim 9.

## Screenshots

| More files than room | Vim 8.0.0000, alone |
| --- | --- |
| ![many files](assets/many.png) | ![Vim 8.0](assets/vim80.png) |

The name alone, without the tabs (`let g:keepingtabs_enabled = 0`):

![the name](assets/name.png)

The options in vim-tuner:

![tuner](assets/tuner.png)

## Installation

The repository follows the standard plugin layout, so any method works.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-keeping-tabs.git
```

Then run `:Helptags` once to build the help tags.

### Vim 8 native packages

No plugin manager needed (see `:help packages`):

```sh
mkdir -p ~/.vim/pack/plugins/start
cd ~/.vim/pack/plugins/start
git clone https://github.com/Alexiisgrd/vim-keeping-tabs.git
vim -u NONE -c 'helptags vim-keeping-tabs/doc' -c q
```

### [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'Alexiisgrd/vim-keeping-tabs'
```

Then `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-keeping-tabs'
```

Then `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-keeping-tabs')
```

Then `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-keeping-tabs')
```

Then `:call dein#install()`.

### Manually

Copy `plugin/`, `autoload/` and `doc/` into `~/.vim/` (or `vimfiles\` on
Windows), then run `:helptags ~/.vim/doc`.

## Usage

The tabs are there at once. In Normal mode:

- **click on a tab** to go to it, or on its `x` to close it;
- **type its number**: `3`, or `12`. Counts such as `3dd` and `12G` work as
  usual: the plugin waits 0.4 second to see if a command follows.

- **`CTRL-W` and `Up`**, from a window at the top, to use the tabs with the
  keyboard:

| Key | Effect |
| --- | --- |
| `Left`, `Right`, `1` to `9` | go to a tab |
| `a` | add a tab: type the name of a file, `Tab` completes it |
| `n` | add an empty tab |
| `x` | close the tab; it asks first if there are changes |
| `Enter` or `Down` | back to the file |

![the keys](assets/focus.png)

With several tabs, `:q` closes the current one only, `:q!` loses its changes,
`:wq` and `:x` write it first. On the last tab they leave Vim, and `:qa` always
does.

| Command | Effect |
| --- | --- |
| `:KeepingTabs new notes.md` | open a file in a new tab |
| `:KeepingTabs 3` | go to tab 3 |
| `:KeepingTabs next`, `:KeepingTabs previous` | go to the tab beside |
| `:KeepingTabs close` | close the current tab, `close 3` for tab 3 |
| `:KeepingTabs! close` | close it and lose its changes |
| `:KeepingTabs` | hide the tabs, or show them again |
| `:KeepingTabs name` | hide the name at the right, or show it again |

Other keys are yours to map. For example:

```vim
nmap <Tab>     <Plug>(keepingtabs-next)
nmap <S-Tab>   <Plug>(keepingtabs-previous)
nmap <Leader>g <Plug>(keepingtabs-go)
nmap <Leader>q <Plug>(keepingtabs-close)
```

`3<Leader>g` goes to tab 3. In a terminal, `<Tab>` is the same key as `CTRL-I`.

For the clicks, the plugin turns the mouse on in Normal mode if it is off. To
select text with the terminal, you then have to hold a key (often Shift, Option
or Fn). `let g:keepingtabs_click = 0` leaves the mouse as it is.

## Configuration

The defaults:

```vim
let g:keepingtabs_enabled = 1
let g:keepingtabs_always = 1         " 0: only from two files
let g:keepingtabs_numbers = 1
let g:keepingtabs_icon = 1           " with vim-eye-con
let g:keepingtabs_problems = 1       " E2 W1
let g:keepingtabs_click = 1          " a click on a tab goes to it
let g:keepingtabs_cross = 1          " an x on each tab, a click closes it
let g:keepingtabs_keys = 1           " 3 goes to tab 3
let g:keepingtabs_delay = 400        " milliseconds to wait for the dd of 3dd
let g:keepingtabs_focus = 1          " CTRL-W and Up goes to the tabs
let g:keepingtabs_hidden = 1         " leave a file without saving it
let g:keepingtabs_quit = 1           " :q closes one tab
let g:keepingtabs_length = 30        " longest name, 0: no limit
let g:keepingtabs_separator = '|'
let g:keepingtabs_name = 1           " the name at the top right
let g:keepingtabs_name_path = 'name' " or 'parent', 'relative', 'full'
let g:keepingtabs_name_length = 40   " longest name, 0: half of the screen
```

Errors and warnings from another linter, here ALE:

```vim
function! AleProblems(buffer) abort
  let found = ale#statusline#Count(a:buffer)
  return [found.error + found.style_error, found.warning + found.style_warning]
endfunction
let g:keepingtabs_source = 'AleProblems'
autocmd User ALELintPost call keepingtabs#redraw()
```

Another plugin can show something at the right of the line, see
`:help keepingtabs-parts`. Everything else is in `:help keepingtabs`.

## Coming from vim-name-drop

The name at the top right was a plugin of its own, now part of this one. Its
settings still work, `:NameDrop` is `:KeepingTabs name`, and you can remove
vim-name-drop. See `:help keepingtabs-name-drop`.

## Running the tests

```sh
test/run.sh                 # with the vim in your PATH
test/run.sh /path/to/vim    # with another Vim, e.g. a Vim 8.0.0000 build
```

## License

MIT, see [LICENSE](LICENSE).
