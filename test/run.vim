" Run the tests from the root of the repository:
"
"   test/run.sh [path/to/vim]
"
" The exit code is 0 when every test passes. They work in new repositories, in
" a temporary folder, with a small explorer in place of vim-tree-mendous.

set nocompatible t_Co=256 encoding=utf-8 hidden noswapfile nomore
let s:root = expand('<sfile>:p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
set columns=80 lines=30
runtime plugin/gitaclue.vim

let s:results = []
let s:dir = resolve(tempname())
let s:fake = tempname()
call mkdir(s:fake . '/autoload', 'p')
call writefile([
      \ 'let g:draws = 0',
      \ 'function! treemendous#buffer() abort',
      \ '  return bufnr("^FakeTree$")',
      \ 'endfunction',
      \ 'function! treemendous#root() abort',
      \ '  return g:fake_root',
      \ 'endfunction',
      \ 'function! treemendous#redraw() abort',
      \ '  let g:draws += 1',
      \ '  let g:texts = map(copy(g:fake_items), "FakeText(v:val)")',
      \ 'endfunction'], s:fake . '/autoload/treemendous.vim')
execute 'set runtimepath^=' . fnameescape(s:fake)

" What the explorer shows after a name, as vim-tree-mendous does it.
function! FakeText(name) abort
  let path = g:fake_root . (a:name ==# '' ? '' : '/' . a:name)
  let texts = []
  for key in sort(keys(g:treemendous_parts))
    let text = call(g:treemendous_parts[key].text, [path, isdirectory(path)])
    if text !=# ''
      call add(texts, text)
    endif
  endfor
  return join(texts)
endfunction

function! s:git(dir, args) abort
  let out = system('git -C ' . shellescape(s:dir . a:dir) . ' -c user.name=test -c user.email=test@example.com '
        \ . '-c commit.gpgsign=false -c init.defaultBranch=main ' . a:args)
  if v:shell_error && a:args !~# '^merge'
    throw 'git ' . a:args . ': ' . out
  endif
endfunction

" Vim 8.0 does not want to make a folder that exists.
function! s:mkdir(path) abort
  if !isdirectory(a:path)
    call mkdir(a:path, 'p')
  endif
endfunction

function! s:write(name, text) abort
  call s:mkdir(fnamemodify(s:dir . a:name, ':h'))
  call writefile([a:text], s:dir . a:name)
endfunction

" A new repository, with files that are committed.
function! s:repo(dir, files) abort
  call s:mkdir(s:dir . a:dir)
  call s:git(a:dir, 'init -q')
  for name in a:files
    call s:write(a:dir . '/' . name, 'one')
  endfor
  call s:git(a:dir, 'add -A')
  call s:git(a:dir, 'commit -q -m one')
endfunction

" Show the fake explorer with these items.
function! s:tree(root, items) abort
  silent! only!
  enew!
  silent! bwipeout! FakeTree
  let g:fake_root = s:dir . a:root
  let g:fake_items = a:items
  runtime autoload/treemendous.vim
  let g:loaded_treemendous = 1
  topleft vnew
  silent! file FakeTree
  setlocal buftype=nofile
  wincmd p
  call gitaclue#refresh()
endfunction

" Wait until the texts are {expected}: git runs in the background.
function! s:expect(expected, name) abort
  let start = reltime()
  while get(g:, 'texts', []) != a:expected && reltimefloat(reltime(start)) < 4
    call getchar(1)
    sleep 10m
  endwhile
  call assert_equal(a:expected, get(g:, 'texts', []), a:name)
endfunction

function! Test_kinds() abort
  call s:repo('/kinds', ['same', 'mod', 'staged', 'both', 'gone', 'old', 'sub/deep/mod', 'sp ace "q"', '.gitignore'])
  call s:write('/kinds/.gitignore', 'ignored')
  call s:git('/kinds', 'commit -qam ignore')
  for name in ['mod', 'staged', 'both', 'sub/deep/mod', 'sp ace "q"', 'new', 'newdir/x/file', 'ignored']
    call s:write('/kinds/' . name, 'two')
  endfor
  call s:git('/kinds', 'add staged both')
  call s:write('/kinds/both', 'three')
  call s:git('/kinds', 'mv old renamed')
  call delete(s:dir . '/kinds/gone')
  let items = ['', 'same', 'mod', 'staged', 'both', 'renamed', 'sub', 'sub/deep', 'sub/deep/mod',
        \ 'sp ace "q"', 'new', 'newdir', 'newdir/x', 'newdir/x/file', 'ignored']
  call s:tree('/kinds', items)
  call s:expect(['+ M ?', '', 'M', '+', '+ M', '+', 'M', 'M', 'M', 'M', '?', '?', '?', '?', ''], 'kinds')
  call assert_equal('+M', gitaclue#status(s:dir . '/kinds/both'))
  " Folders without the status of their files.
  let g:gitaclue_folders = 0
  call gitaclue#refresh()
  call s:expect(['', '', 'M', '+', '+ M', '+', '', '', 'M', 'M', '?', '?', '?', '?', ''], 'folders')
  unlet g:gitaclue_folders
  " The root is a folder of the repository.
  call s:tree('/kinds/sub', ['deep', 'deep/mod'])
  call s:expect(['M', 'M'], 'below')
endfunction

function! Test_conflict() abort
  call s:repo('/conflict', ['file'])
  call s:git('/conflict', 'checkout -q -b other')
  call s:write('/conflict/file', 'other')
  call s:git('/conflict', 'commit -qam other')
  call s:git('/conflict', 'checkout -q -')
  call s:write('/conflict/file', 'mine')
  call s:git('/conflict', 'commit -qam mine')
  call s:git('/conflict', 'merge other')
  call s:tree('/conflict', ['file'])
  call s:expect(['!'], 'conflict')
endfunction

function! Test_nested() abort
  " Repositories in a folder that is not one, as with ~/.vim/bundle.
  call s:repo('/many/a', ['f'])
  call s:repo('/many/b', ['f'])
  call s:write('/many/a/f', 'two')
  call s:write('/many/plain/f', 'x')
  call s:tree('/many', ['a', 'a/f', 'b', 'b/f', 'plain', 'plain/f'])
  call s:expect(['M', 'M', '', '', '', ''], 'nested')
  " In a repository: it is not tracked, but its files have their own status.
  call s:repo('/outer', ['f'])
  call s:repo('/outer/inner', ['f', 'g'])
  call s:write('/outer/inner/g', 'two')
  call s:tree('/outer', ['f', 'inner', 'inner/f', 'inner/g'])
  call s:expect(['', 'M ?', '', 'M'], 'inside')
endfunction

function! Test_updates() abort
  call s:repo('/updates', ['f', 'g'])
  call s:tree('/updates', ['f', 'g'])
  sleep 200m
  call s:expect(['', ''], 'clean')
  execute 'edit' fnameescape(s:dir . '/updates/f')
  call setline(1, 'two')
  silent write
  call s:expect(['M', ''], 'written')
  call s:git('/updates', 'add -A')
  doautocmd <nomodeline> FocusGained
  call s:expect(['+', ''], 'staged')
  " Drawn only when something changed.
  let draws = g:draws
  doautocmd <nomodeline> FocusGained
  for i in range(30)
    call getchar(1)
    sleep 10m
  endfor
  call assert_equal(draws, g:draws)
  call s:git('/updates', 'commit -qm two')
  let before = getftime(s:dir . '/updates/.git/index')
  doautocmd <nomodeline> FocusGained
  call s:expect(['', ''], 'committed')
  " Nothing is written in the repository.
  call assert_equal(before, getftime(s:dir . '/updates/.git/index'))
endfunction

function! Test_options() abort
  call s:repo('/options', ['f'])
  call s:write('/options/f', 'two')
  call s:write('/options/new', 'x')
  let g:gitaclue_modified = '*'
  let g:gitaclue_untracked = ''
  call s:tree('/options', ['f', 'new'])
  call s:expect(['*', ''], 'marks')
  unlet g:gitaclue_modified g:gitaclue_untracked
  GitAClue
  call s:expect(['', ''], 'off')
  call assert_equal('', gitaclue#status(s:dir . '/options/f'))
  GitAClue
  call s:expect(['M', '?'], 'on')
endfunction

" The marks of a netrw buffer: {line: text of the sign}.
function! s:signs() abort
  let signs = {}
  for line in split(execute('sign place buffer=' . bufnr('%')), "\n")
    let found = matchlist(line, 'line=\(\d\+\).*name=\(GitAClue\d\+\)')
    if !empty(found)
      let signs[found[1]] = matchstr(execute('sign list ' . found[2]), 'text=\zs\S\+')
    endif
  endfor
  return signs
endfunction

function! Test_netrw() abort
  call s:repo('/net', ['f', 'run.sh', 'sub/g', 'z'])
  for name in ['f', 'sub/g', 'new']
    call s:write('/net/' . name, 'two')
  endfor
  call s:git('/net', 'add f')
  let g:loaded_treemendous = 0
  silent! only!
  for [style, lines, expected] in [
        \ [0, ['" Netrw', '../', './', 'sub/', 'f', 'new', 'run.sh*', 'z'], {'4': 'M', '5': '+', '6': '?'}],
        \ [1, ['../', 'sub/       96 Sun Dec', 'f       4 Sun Dec', 'z       4 Sun'], {'2': 'M', '3': '+'}],
        \ [3, [s:dir . '/net/', '| sub/', '| | g', '| f', '| z'], {'2': 'M', '3': 'M', '4': '+'}],
        \ [2, ['sub/   f   new'], {}]]
    enew!
    " In a tree, the last folder opened is not its top.
    let w:netrw_treetop = s:dir . '/net/'
    let b:netrw_curdir = s:dir . '/net' . (style == 3 ? '/sub' : '')
    let w:netrw_liststyle = style
    call setline(1, lines)
    setlocal buftype=nofile
    set filetype=netrw
    call gitaclue#refresh()
    let start = reltime()
    while s:signs() != expected && reltimefloat(reltime(start)) < 4
      call getchar(1)
      sleep 10m
    endwhile
    call assert_equal(expected, s:signs(), 'style ' . style)
  endfor
  bprevious
  let g:gitaclue_netrw = 0
  call gitaclue#refresh()
  call assert_equal({}, s:signs())
  unlet g:gitaclue_netrw
endfunction

function! Test_tuner() abort
  let help = join(readfile(s:root . '/doc/gitaclue.txt'), "\n")
  for option in g:tuner_registry['vim-git-a-clue'].options
    call assert_match('\*g:' . option.name . '\*', help)
  endfor
  for scheme in ['desert', 'default']
    execute 'colorscheme' scheme
    call assert_match('links to WarningMsg', execute('highlight GitAClueModified'), scheme)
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

function! s:run() abort
  let failed = 0
  " test/run.sh gives a CTRL-D to Vim.
  while getchar(1)
    call getchar(0)
  endwhile
  for name in ['Test_kinds', 'Test_conflict', 'Test_nested', 'Test_updates', 'Test_options', 'Test_netrw',
        \ 'Test_tuner', 'Test_french', 'Test_ascii']
    let v:errors = []
    try
      call call(name, [])
    catch
      call add(v:errors, v:exception . ' @ ' . v:throwpoint)
    endtry
    if empty(v:errors)
      call add(s:results, 'ok   ' . name)
    else
      let failed += 1
      call add(s:results, 'FAIL ' . name)
      call extend(s:results, map(copy(v:errors), '"     " . v:val'))
    endif
  endfor
  call add(s:results, printf('%s -- Vim %d.%d', failed ? 'FAILED' : 'PASSED',
        \ v:version / 100, v:version % 100))
  if $GITACLUE_TEST_OUT !=# ''
    call writefile(s:results, $GITACLUE_TEST_OUT)
  endif
  call delete(s:dir, 'rf')
  call delete(s:fake, 'rf')
  if failed
    cquit!
  endif
  qall!
endfunction

autocmd VimEnter * nested call s:run()
