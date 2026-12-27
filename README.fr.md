# vim-git-a-clue

[English](README.md) | Français

**L'état Git de vos fichiers, dans l'explorateur de fichiers.** Pour tous les
Vim depuis 8.0.

![les marques dans l'explorateur](assets/demo.gif)

| Marque | État |
| --- | --- |
| `M` | modifié, pas indexé |
| `+` | indexé, pour le prochain commit |
| `?` | non suivi, nouveau pour Git |
| `!` | conflit, à résoudre |

- **Deux explorateurs** :
  [vim-tree-mendous](https://github.com/Alexiisgrd/vim-tree-mendous), et netrw,
  celui qui est fourni avec Vim. Rien à régler.
- **Les dossiers aussi** : un dossier a les marques de ce qu'il contient.
- **Plusieurs dépôts à la fois** : dans le dossier de vos plugins, chacun a son
  propre état.
- **Jamais gênant** : Git tourne en arrière-plan, Vim ne l'attend pas.
- **Lecture seule** : rien n'est écrit dans vos dépôts.
- **Marche avec [vim-tuner](https://github.com/Alexiisgrd/vim-tuner)** pour les
  options. Il n'est pas nécessaire.
- **ASCII simple**, dans les couleurs de votre thème.
- Testé sur Vim 8.0.0000 et sur Vim 9.

## Captures d'écran

| Dans netrw, sans aucun autre plugin | Vim 8.0.0000 |
| --- | --- |
| ![netrw](assets/netrw.png) | ![Vim 8.0](assets/vim80.png) |

Les options dans vim-tuner :

![tuner](assets/tuner.png)

## Installation

Le dépôt suit l'organisation habituelle des plugins : toutes les méthodes
conviennent.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-git-a-clue.git
```

Lancez ensuite `:Helptags` une fois pour créer les index de l'aide.

### Paquets natifs de Vim 8

Aucun gestionnaire de plugins n'est nécessaire (voir `:help packages`) :

```sh
mkdir -p ~/.vim/pack/plugins/start
cd ~/.vim/pack/plugins/start
git clone https://github.com/Alexiisgrd/vim-git-a-clue.git
vim -u NONE -c 'helptags vim-git-a-clue/doc' -c q
```

### [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'Alexiisgrd/vim-git-a-clue'
```

Puis `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-git-a-clue'
```

Puis `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-git-a-clue')
```

Puis `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-git-a-clue')
```

Puis `:call dein#install()`.

### À la main

Copiez `plugin/`, `autoload/` et `doc/` dans `~/.vim/` (ou `vimfiles\` sous
Windows), puis lancez `:helptags ~/.vim/doc`.

Git 2.15 ou plus récent doit aussi être installé.

## Utilisation

Ouvrez l'explorateur : `:TreeMendous`, ou `:Explore` pour netrw. Les marques
arrivent tout de suite. `:GitAClue` les cache, ou les montre de nouveau ; pour
avoir une touche :

```vim
nmap <Leader>g <Plug>(gitaclue)
```

Elles sont mises à jour quand vous écrivez un fichier, ouvrez un dossier,
revenez dans Vim, ou vous arrêtez quelques secondes.

## Configuration

Les valeurs par défaut :

```vim
let g:gitaclue_enabled = 1
let g:gitaclue_folders = 1       " des marques sur les dossiers
let g:gitaclue_modified = 'M'
let g:gitaclue_staged = '+'
let g:gitaclue_untracked = '?'
let g:gitaclue_conflict = '!'
let g:gitaclue_netrw = 1         " des marques dans netrw
```

Une marque vide, `''`, cache cet état. Un autre explorateur peut montrer les
marques aussi, voir `:help gitaclue-functions@fr`. Tout le reste est dans
`:help gitaclue@fr`.

## Lancer les tests

```sh
test/run.sh                 # avec le vim de votre PATH
test/run.sh /path/to/vim    # avec un autre Vim, par exemple un Vim 8.0.0000
```

## Licence

MIT, voir [LICENSE](LICENSE).
