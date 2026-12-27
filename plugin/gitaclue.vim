" gitaclue.vim - the Git status of the files, in the file explorer
" In vim-tree-mendous, and in netrw, the explorer that comes with Vim.
" Requires: Vim 8.0 or later with +signs, +job and +timers, and git 2.15.
" License:  MIT (see LICENSE)

if exists('g:loaded_gitaclue') || &compatible || v:version < 800
      \ || !has('signs') || !has('job') || !has('timers')
  finish
endif
let g:loaded_gitaclue = 1

let s:save_cpo = &cpo
set cpo&vim

command! -bar GitAClue call gitaclue#toggle()
nnoremap <silent> <Plug>(gitaclue) :<C-u>GitAClue<CR>

" No colors of its own: the standard groups, so the color theme decides.
function! s:highlights() abort
  highlight default link GitAClueConflict  Error
  highlight default link GitAClueStaged    String
  highlight default link GitAClueModified  WarningMsg
  highlight default link GitAClueUntracked Comment
endfunction
call s:highlights()

augroup gitaclue_start
  autocmd!
  autocmd ColorScheme * call s:highlights()
  autocmd VimEnter * call gitaclue#start()
augroup END
if v:vim_did_enter
  call gitaclue#start()
endif

" vim-tree-mendous calls these functions for each line. One part for each
" status, for the colors. This only fills a dictionary: the plugin is not
" needed.
if !exists('g:treemendous_parts')
  let g:treemendous_parts = {}
endif
if type(g:treemendous_parts) == type({})
  call extend(g:treemendous_parts, {
        \ 'git1': {'text': 'gitaclue#conflict', 'group': 'GitAClueConflict'},
        \ 'git2': {'text': 'gitaclue#staged', 'group': 'GitAClueStaged'},
        \ 'git3': {'text': 'gitaclue#modified', 'group': 'GitAClueModified'},
        \ 'git4': {'text': 'gitaclue#untracked', 'group': 'GitAClueUntracked'},
        \ }, 'keep')
endif

" Options shown in vim-tuner (:Tuner), if it is there.
if !exists('g:tuner_registry')
  let g:tuner_registry = {}
endif
let g:tuner_registry['vim-git-a-clue'] = {
      \ 'description': 'Git status of the files in the explorer: M, ?, + (:GitAClue).',
      \ 'description_fr': 'Etat Git des fichiers dans l''explorateur : M, ?, + (:GitAClue).',
      \ 'options': [
      \   {'name': 'gitaclue_enabled', 'type': 'bool', 'default': 1, 'on_change': 'gitaclue#refresh',
      \    'description': 'Show the status of the files.',
      \    'description_fr': 'Montrer l''etat des fichiers.'},
      \   {'name': 'gitaclue_folders', 'type': 'bool', 'default': 1, 'on_change': 'gitaclue#refresh',
      \    'description': 'Show on a folder the status of what is in it.',
      \    'description_fr': 'Montrer sur un dossier l''etat de ce qu''il contient.'},
      \   {'name': 'gitaclue_modified', 'type': 'string', 'default': 'M', 'on_change': 'gitaclue#refresh',
      \    'description': 'Mark of a file with changes that are not staged. '''': none.',
      \    'description_fr': 'Marque d''un fichier avec des changements non indexes. '''' : aucune.'},
      \   {'name': 'gitaclue_staged', 'type': 'string', 'default': '+', 'on_change': 'gitaclue#refresh',
      \    'description': 'Mark of a file with staged changes. '''': none.',
      \    'description_fr': 'Marque d''un fichier avec des changements indexes. '''' : aucune.'},
      \   {'name': 'gitaclue_untracked', 'type': 'string', 'default': '?', 'on_change': 'gitaclue#refresh',
      \    'description': 'Mark of a file that Git does not track. '''': none.',
      \    'description_fr': 'Marque d''un fichier que Git ne suit pas. '''' : aucune.'},
      \   {'name': 'gitaclue_conflict', 'type': 'string', 'default': '!', 'on_change': 'gitaclue#refresh',
      \    'description': 'Mark of a file with conflicts. '''': none.',
      \    'description_fr': 'Marque d''un fichier en conflit. '''' : aucune.'},
      \   {'name': 'gitaclue_netrw', 'type': 'bool', 'default': 1, 'on_change': 'gitaclue#refresh',
      \    'description': 'Show the marks in netrw, the explorer of Vim, too.',
      \    'description_fr': 'Montrer aussi les marques dans netrw, l''explorateur de Vim.'},
      \ ]}

let &cpo = s:save_cpo
unlet s:save_cpo
