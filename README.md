# vim-git-a-clue

English | [French](README.fr.md)

**The Git status of your files, in the file explorer.** For every Vim from 8.0
on.

![the marks in the explorer](assets/demo.gif)

| Mark | Status |
| --- | --- |
| `M` | modified, not staged |
| `+` | staged, for the next commit |
| `?` | untracked, new for Git |
| `!` | conflict, to be solved |

- **Two explorers**:
  [vim-tree-mendous](https://github.com/Alexiisgrd/vim-tree-mendous), and netrw,
  the one that comes with Vim. Nothing to set.
- **Folders too**: a folder has the marks of what is in it.
- **Several repositories at once**: in the folder of your plugins, each one has
  its own status.
- **Never in the way**: Git runs in the background, Vim does not wait for it.
- **Read only**: nothing is written in your repositories.
- **Works with [vim-tuner](https://github.com/Alexiisgrd/vim-tuner)** for the
  options. It is not needed.
- **Plain ASCII**, in the colors of your color scheme.
- Tested on Vim 8.0.0000 and on Vim 9.

## Screenshots

| In netrw, without any other plugin | Vim 8.0.0000 |
| --- | --- |
| ![netrw](assets/netrw.png) | ![Vim 8.0](assets/vim80.png) |

The options in vim-tuner:

![tuner](assets/tuner.png)

## Installation

The repository follows the standard plugin layout, so any method works.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-git-a-clue.git
```

Then run `:Helptags` once to build the help tags.

### Vim 8 native packages

No plugin manager needed (see `:help packages`):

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

Then `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-git-a-clue'
```

Then `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-git-a-clue')
```

Then `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-git-a-clue')
```

Then `:call dein#install()`.

### Manually

Copy `plugin/`, `autoload/` and `doc/` into `~/.vim/` (or `vimfiles\` on
Windows), then run `:helptags ~/.vim/doc`.

Git 2.15 or later has to be installed too.

## Usage

Open the explorer: `:TreeMendous`, or `:Explore` for netrw. The marks come at
once. `:GitAClue` hides them, or shows them again; to have a key for it:

```vim
nmap <Leader>g <Plug>(gitaclue)
```

They are updated when you write a file, open a folder, come back to Vim, or
rest for a few seconds.

## Configuration

The defaults:

```vim
let g:gitaclue_enabled = 1
let g:gitaclue_folders = 1       " marks on the folders
let g:gitaclue_modified = 'M'
let g:gitaclue_staged = '+'
let g:gitaclue_untracked = '?'
let g:gitaclue_conflict = '!'
let g:gitaclue_netrw = 1         " marks in netrw
```

An empty mark, `''`, hides that status. Another explorer can show the marks too,
see `:help gitaclue-functions`. Everything else is in `:help gitaclue`.

## Running the tests

```sh
test/run.sh                 # with the vim in your PATH
test/run.sh /path/to/vim    # with another Vim, e.g. a Vim 8.0.0000 build
```

## License

MIT, see [LICENSE](LICENSE).
