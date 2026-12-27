# vim-keeping-tabs

[English](README.md) | Français

**Un onglet par fichier ouvert**, en haut de l'écran, avec `*` quand il est
modifié et le nombre de ses erreurs et alertes, et **le nom du fichier courant
surligné** en haut à droite. Pour tous les Vim depuis 8.0.

![les onglets](assets/demo.gif)

```
 1 brew.sh E2 W1 x | 2 coffee.lua* x | 3 notes.md x         coffee.lua
```

- **Des fichiers, pas des pages d'onglets** : chaque fichier que vous ouvrez a
  son onglet.
- **Même nom, aucun doute** : `src/main.c` et `test/main.c` montrent leur
  dossier.
- **Beaucoup de fichiers** : les onglets autour du fichier courant, et combien
  il en reste de chaque côté.
- **Cliquez sur un onglet, ou tapez son numéro** : `3` va à l'onglet 3, et
  `3dd` supprime toujours trois lignes.
- **Un clic sur le `x`** d'un onglet le ferme ; il demande d'abord s'il y a des
  changements.
- **Au clavier** : `CTRL-W` puis `Haut` va dans les onglets, où les flèches se
  déplacent, `a` ajoute un fichier et `x` en ferme un.
- **Pas besoin d'enregistrer** avant de changer d'onglet : les changements y
  restent.
- **`:q` ferme un onglet**, pas Vim, et vos fenêtres restent comme elles sont.
- **Le nom toujours à la même place**, quelles que soient les fenêtres dessous.
  Il marche sans les onglets aussi.
- **Erreurs et alertes** de
  [vim-lspkit](https://github.com/Alexiisgrd/vim-lspkit) sans rien régler, ou
  de n'importe quel linter avec une petite fonction.
- **Marche avec** [vim-eye-con](https://github.com/Alexiisgrd/vim-eye-con) pour
  les icônes et [vim-tuner](https://github.com/Alexiisgrd/vim-tuner) pour les
  options. Aucun de ces plugins n'est nécessaire.
- **ASCII simple**, dans les couleurs de votre thème.
- Testé sur Vim 8.0.0000 et sur Vim 9.

## Captures d'écran

| Plus de fichiers que de place | Vim 8.0.0000, seul |
| --- | --- |
| ![beaucoup de fichiers](assets/many.png) | ![Vim 8.0](assets/vim80.png) |

Le nom seul, sans les onglets (`let g:keepingtabs_enabled = 0`) :

![le nom](assets/name.png)

Les options dans vim-tuner :

![tuner](assets/tuner.png)

## Installation

Le dépôt suit l'organisation habituelle des plugins : toutes les méthodes
conviennent.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-keeping-tabs.git
```

Lancez ensuite `:Helptags` une fois pour créer les index de l'aide.

### Paquets natifs de Vim 8

Aucun gestionnaire de plugins n'est nécessaire (voir `:help packages`) :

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

Puis `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-keeping-tabs'
```

Puis `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-keeping-tabs')
```

Puis `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-keeping-tabs')
```

Puis `:call dein#install()`.

### À la main

Copiez `plugin/`, `autoload/` et `doc/` dans `~/.vim/` (ou `vimfiles\` sous
Windows), puis lancez `:helptags ~/.vim/doc`.

## Utilisation

Les onglets sont là tout de suite. En mode normal :

- **cliquez sur un onglet** pour y aller, ou sur son `x` pour le fermer ;
- **tapez son numéro** : `3`, ou `12`. Les nombres comme `3dd` et `12G`
  marchent comme d'habitude : le plugin attend 0,4 seconde pour voir si une
  commande suit.

- **`CTRL-W` puis `Haut`**, depuis une fenêtre du haut, pour utiliser les
  onglets au clavier :

| Touche | Effet |
| --- | --- |
| `Gauche`, `Droite`, `1` à `9` | aller à un onglet |
| `a` | ajouter un onglet : tapez le nom d'un fichier, `Tab` le complète |
| `n` | ajouter un onglet vide |
| `x` | fermer l'onglet ; il demande d'abord s'il y a des changements |
| `Entrée` ou `Bas` | retour au fichier |

![les touches](assets/focus.png)

Avec plusieurs onglets, `:q` ferme seulement l'onglet courant, `:q!` perd ses
changements, `:wq` et `:x` l'écrivent d'abord. Sur le dernier onglet, elles
quittent Vim, et `:qa` le fait toujours.

| Commande | Effet |
| --- | --- |
| `:KeepingTabs new notes.md` | ouvrir un fichier dans un nouvel onglet |
| `:KeepingTabs 3` | aller à l'onglet 3 |
| `:KeepingTabs next`, `:KeepingTabs previous` | aller à l'onglet d'à côté |
| `:KeepingTabs close` | fermer l'onglet courant, `close 3` pour l'onglet 3 |
| `:KeepingTabs! close` | le fermer et perdre ses changements |
| `:KeepingTabs` | cacher les onglets, ou les montrer de nouveau |
| `:KeepingTabs name` | cacher le nom à droite, ou le montrer de nouveau |

Les autres touches sont à vous. Par exemple :

```vim
nmap <Tab>     <Plug>(keepingtabs-next)
nmap <S-Tab>   <Plug>(keepingtabs-previous)
nmap <Leader>g <Plug>(keepingtabs-go)
nmap <Leader>q <Plug>(keepingtabs-close)
```

`3<Leader>g` va à l'onglet 3. Dans un terminal, `<Tab>` est la même touche que
`CTRL-I`.

Pour les clics, le plugin active la souris en mode normal si elle est coupée.
Pour sélectionner du texte avec le terminal, il faut alors tenir une touche
(souvent Shift, Option ou Fn). `let g:keepingtabs_click = 0` laisse la souris
comme elle est.

## Configuration

Les valeurs par défaut :

```vim
let g:keepingtabs_enabled = 1
let g:keepingtabs_always = 1         " 0 : à partir de deux fichiers
let g:keepingtabs_numbers = 1
let g:keepingtabs_icon = 1           " avec vim-eye-con
let g:keepingtabs_problems = 1       " E2 W1
let g:keepingtabs_click = 1          " un clic sur un onglet y va
let g:keepingtabs_cross = 1          " un x par onglet, un clic le ferme
let g:keepingtabs_keys = 1           " 3 va à l'onglet 3
let g:keepingtabs_delay = 400        " millisecondes d'attente du dd de 3dd
let g:keepingtabs_focus = 1          " CTRL-W puis Haut va dans les onglets
let g:keepingtabs_hidden = 1         " quitter un fichier sans l'enregistrer
let g:keepingtabs_quit = 1           " :q ferme un onglet
let g:keepingtabs_length = 30        " nom le plus long, 0 : pas de limite
let g:keepingtabs_separator = '|'
let g:keepingtabs_name = 1           " le nom en haut à droite
let g:keepingtabs_name_path = 'name' " ou 'parent', 'relative', 'full'
let g:keepingtabs_name_length = 40   " nom le plus long, 0 : la moitié de l'écran
```

Les erreurs et les alertes d'un autre linter, ici ALE :

```vim
function! AleProblems(buffer) abort
  let found = ale#statusline#Count(a:buffer)
  return [found.error + found.style_error, found.warning + found.style_warning]
endfunction
let g:keepingtabs_source = 'AleProblems'
autocmd User ALELintPost call keepingtabs#redraw()
```

Un autre plugin peut montrer quelque chose à droite de la ligne, voir `:help
keepingtabs-parts@fr`. Tout le reste est dans `:help keepingtabs@fr`.

## Venir de vim-name-drop

Le nom en haut à droite était un plugin à part, qui fait maintenant partie de
celui-ci. Ses réglages marchent toujours, `:NameDrop` est `:KeepingTabs name`,
et vous pouvez enlever vim-name-drop. Voir `:help keepingtabs-name-drop@fr`.

## Lancer les tests

```sh
test/run.sh                 # avec le vim de votre PATH
test/run.sh /path/to/vim    # avec un autre Vim, par exemple un Vim 8.0.0000
```

## Licence

MIT, voir [LICENSE](LICENSE).
