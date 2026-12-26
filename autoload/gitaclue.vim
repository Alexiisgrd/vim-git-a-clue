" autoload/gitaclue.vim - ask Git for the status, give it to the explorers
"
" "git status" runs in the background, once for each repository on the screen:
" the one of the root of the explorer, and those of the folders that have a
" .git in them. The explorers only read what is already known.

let s:save_cpo = &cpo
set cpo&vim

let s:on = 0
" folder -> {'flags': {path: flags}, 'known': 1 when it is in a repository}
let s:repos = {}
" Folders without a .git, until the next refresh.
let s:plain = {}
" Folders to ask, and the jobs that run: number -> {'job', 'dir', 'file'}.
let s:queue = []
let s:jobs = {}
let s:number = 0
let s:max_jobs = 4
let s:timer = -1
let s:draw_timer = -1
let s:time = reltime()
let s:drawing = 0
let s:root = ''
" The last answer of s:flags(): each line of the explorer asks four times.
let s:last = ['', 0]
" netrw buffer -> ids of its signs
let s:signs = {}
let s:next_id = 7701000

let s:STAGED = 1
let s:MODIFIED = 2
let s:UNTRACKED = 4
let s:CONFLICT = 8

function! s:opt(name, default) abort
  let value = get(g:, 'gitaclue_' . a:name, a:default)
  return type(value) == type(a:default) ? value : a:default
endfunction

" ------------------------------------------------------------------- paths

function! s:clean(path) abort
  let path = substitute(has('win32') ? tr(a:path, '\', '/') : a:path, '/\+$', '', '')
  return path ==# '' ? '/' : path
endfunction

function! s:join(dir, name) abort
  return (a:dir ==# '/' ? '' : a:dir) . '/' . a:name
endfunction

function! s:parent(path) abort
  let parent = substitute(a:path, '/[^/]*$', '', '')
  return parent ==# '' ? '/' : parent
endfunction

" ------------------------------------------------------------------ status

" The flags of a path. The nearest repository above it knows them. A folder
" that is a repository also has the ones of its files.
function! s:flags(path, folder) abort
  let path = s:clean(a:path)
  if s:last[0] ==# path
    return s:last[1]
  endif
  let flags = 0
  if a:folder
    call s:discover(path)
    if has_key(s:repos, path)
      let flags = s:only(get(s:repos[path].flags, path, 0))
    endif
  endif
  let dir = path
  while dir !=# s:parent(dir)
    let dir = s:parent(dir)
    if has_key(s:repos, dir) && s:repos[dir].known
      let flags = or(flags, s:inside(s:repos[dir].flags, dir, path, a:folder))
      break
    endif
  endwhile
  let s:last = [path, flags]
  return flags
endfunction

function! s:only(flags) abort
  return s:opt('folders', 1) ? a:flags : 0
endfunction

" Git gives a new folder without its files.
function! s:inside(flags, dir, path, folder) abort
  if has_key(a:flags, a:path)
    let found = a:flags[a:path]
    " 16: this folder itself is not tracked.
    return and(found, 16) ? s:UNTRACKED : a:folder ? s:only(found) : found
  endif
  let dir = s:parent(a:path)
  while strlen(dir) > strlen(a:dir)
    if and(get(a:flags, dir, 0), 16)
      return s:UNTRACKED
    endif
    let dir = s:parent(dir)
  endwhile
  return 0
endfunction

" Turn the output of "git status -z" into flags, for {dir} and what is in it.
" {prefix}: the path of {dir} in its repository.
function! s:parse(dir, prefix, output) abort
  let flags = {}
  let entries = split(a:output, "\n", 1)
  let i = 0
  while i < len(entries)
    let entry = entries[i]
    let i += 1
    if entry !~# '^[ MADRCUT?!]\{2} .'
      continue
    endif
    let kind = entry[0:1]
    let paths = [[entry[3:], kind ==# '??' ? s:UNTRACKED
          \ : kind =~# 'U\|AA\|DD' ? s:CONFLICT
          \ : kind ==# '!!' ? 0
          \ : (kind[0] ==# ' ' ? 0 : s:STAGED) + (kind[1] ==# ' ' ? 0 : s:MODIFIED)]]
    if kind =~# '[RC]'
      " Then comes the old path.
      if kind =~# 'R'
        call add(paths, [get(entries, i, ''), s:STAGED])
      endif
      let i += 1
    endif
    for [path, flag] in paths
      if !flag || strpart(path, 0, strlen(a:prefix)) !=# a:prefix
        continue
      endif
      let path = strpart(path, strlen(a:prefix))
      if path =~# '/$'
        let path = substitute(path, '/$', '', '')
        let flag = or(flag, 16)
      endif
      let full = path ==# '' ? a:dir : s:join(a:dir, path)
      let flags[full] = or(get(flags, full, 0), flag)
      let flag = and(flag, 15)
      while strlen(full) > strlen(a:dir) && full !=# '/'
        let full = s:parent(full)
        let flags[full] = or(get(flags, full, 0), flag)
      endwhile
    endfor
  endwhile
  return flags
endfunction

" -------------------------------------------------------------------- jobs

" Run git; its output goes to a file. Nobody reads its errors, but Vim is told
" at once when that pipe closes. core.fsmonitor may name a program to run: not
" for a folder that only shows in an explorer.
function! s:run(dir, args, done) abort
  let s:number += 1
  let number = s:number
  let file = tempname()
  let s:jobs[number] = {'dir': a:dir, 'file': file, 'done': a:done}
  let s:jobs[number].job = job_start(['git', '--no-optional-locks', '-c', 'core.fsmonitor=false',
        \ '-C', a:dir] + a:args, {'in_io': 'null', 'out_io': 'file', 'out_name': file, 'err_io': 'pipe',
        \ 'close_cb': function('s:closed', [number])})
  if job_status(s:jobs[number].job) ==# 'fail'
    call remove(s:jobs, number)
  endif
endfunction

function! s:closed(number, channel) abort
  if !has_key(s:jobs, a:number)
    return
  endif
  let item = s:jobs[a:number]
  for i in range(50)
    if job_status(item.job) !=# 'run'
      break
    endif
    sleep 2m
  endfor
  " readfile() gives a line break for each NUL.
  let output = ''
  if job_info(item.job).exitval == 0 && filereadable(item.file)
    let output = join(readfile(item.file, 'b'), "\r")
  else
    let output = 'fatal'
  endif
  call delete(item.file)
  call remove(s:jobs, a:number)
  if s:on
    call call(item.done, [item.dir, output])
    call s:next()
  endif
endfunction

function! s:next() abort
  while len(s:jobs) < s:max_jobs && !empty(s:queue)
    let dir = remove(s:queue, 0)
    if !isdirectory(dir)
      if has_key(s:repos, dir)
        call remove(s:repos, dir)
      endif
    elseif getftype(s:join(dir, '.git')) !=# ''
      call s:ask(dir, '')
    else
      call s:run(dir, ['rev-parse', '--show-prefix'], function('s:prefix'))
    endif
  endwhile
endfunction

function! s:prefix(dir, output) abort
  if a:output ==# 'fatal'
    call s:store(a:dir, 0, {})
  else
    call s:ask(a:dir, substitute(a:output, '\r$', '', ''))
  endif
endfunction

function! s:ask(dir, prefix) abort
  call s:run(a:dir, ['status', '--porcelain', '-z',
        \ '--untracked-files=' . (s:opt('untracked', '?') ==# '' ? 'no' : 'normal'), '--', '.'],
        \ function('s:answer', [a:prefix]))
endfunction

function! s:answer(prefix, dir, output) abort
  if a:output ==# 'fatal'
    return s:store(a:dir, 0, {})
  endif
  let output = &encoding ==# 'utf-8' ? a:output : iconv(a:output, 'utf-8', &encoding)
  call s:store(a:dir, 1, s:parse(a:dir, a:prefix, output))
endfunction

function! s:store(dir, known, flags) abort
  let new = {'known': a:known, 'flags': a:flags}
  if get(s:repos, a:dir, {}) != new
    let s:repos[a:dir] = new
    let s:last = ['', 0]
    call s:draw_soon(0)
  endif
endfunction

" Ask for a folder that was not asked yet.
function! s:want(dir) abort
  if !has_key(s:repos, a:dir)
    let s:repos[a:dir] = {'known': 0, 'flags': {}}
    call add(s:queue, a:dir)
    call s:soon(0)
  endif
endfunction

function! s:discover(dir) abort
  if !has_key(s:repos, a:dir) && !has_key(s:plain, a:dir)
    if getftype(s:join(a:dir, '.git')) !=# ''
      call s:want(a:dir)
    else
      let s:plain[a:dir] = 1
    endif
  endif
endfunction

" ----------------------------------------------------------------- refresh

function! s:tree() abort
  return get(g:, 'loaded_treemendous', 0) && exists('*treemendous#buffer')
        \ && bufwinnr(treemendous#buffer()) > 0
endfunction

function! s:netrw_buffers() abort
  let buffers = {}
  for info in s:opt('netrw', 1) ? getwininfo() : []
    if getbufvar(info.bufnr, '&filetype') ==# 'netrw' && info.tabnr == tabpagenr()
      let buffers[info.bufnr] = 1
    endif
  endfor
  return map(keys(buffers), 'str2nr(v:val)')
endfunction

function! s:visible() abort
  return s:tree() || !empty(s:netrw_buffers())
endfunction

" Ask what is in the queue now, and everything again when {all}.
function! s:soon(all) abort
  let s:all = get(s:, 'all', 0) || a:all
  if s:timer < 0
    let s:timer = timer_start(30, function('s:refresh'))
  endif
endfunction

function! s:refresh(timer) abort
  let s:timer = -1
  if !s:on
    return
  endif
  let all = s:all
  let s:all = 0
  if all && s:visible()
    let s:time = reltime()
    let s:plain = {}
    if s:tree() && s:clean(treemendous#root()) !=# s:root
      let s:root = s:clean(treemendous#root())
      " Keep what is known of the folders that still show.
      let inside = s:root ==# '/' ? '/' : s:root . '/'
      call filter(s:repos, 'stridx(v:key . "/", inside) == 0')
      call s:draw_soon(100)
    endif
    for dir in (s:tree() ? [s:root] : []) + map(s:netrw_buffers(), 's:top(v:val)')
      if !has_key(s:repos, dir)
        let s:repos[dir] = {'known': 0, 'flags': {}}
      endif
    endfor
    let s:queue = keys(s:repos)
  endif
  call s:next()
endfunction

" git add or git commit in another terminal: look again when the user rests,
" not more than every 5 seconds.
function! s:rest() abort
  if reltimefloat(reltime(s:time)) > 5 && s:visible()
    call s:soon(1)
  endif
endfunction

" Draw when the user is not in the middle of something: the explorer is drawn
" from its own window, which would end Visual mode.
function! s:draw_soon(delay) abort
  if s:draw_timer < 0
    let s:draw_timer = timer_start(a:delay, function('s:draw'))
  endif
endfunction

function! s:draw(timer) abort
  let s:draw_timer = -1
  if mode(1) !=# 'n' || getcmdwintype() !=# ''
    return s:draw_soon(300)
  endif
  let s:drawing = 1
  try
    if s:tree()
      call treemendous#redraw()
    endif
    call s:netrw()
  finally
    let s:drawing = 0
  endtry
  redraw
  if exists('#User#GitAClueChanged')
    doautocmd <nomodeline> User GitAClueChanged
  endif
endfunction

" ------------------------------------------------------- the parts of a line

function! s:mark(path, folder, flag, name, default) abort
  if !s:on
    return ''
  endif
  if !s:drawing && (reltimefloat(reltime(s:time)) > 1 || s:clean(treemendous#root()) !=# s:root)
    " The explorer is drawn by itself: a folder was opened, a file added...
    let s:time = reltime()
    call s:soon(1)
  endif
  return and(s:flags(a:path, a:folder), a:flag) ? s:opt(a:name, a:default) : ''
endfunction

function! gitaclue#conflict(path, folder) abort
  return s:mark(a:path, a:folder, s:CONFLICT, 'conflict', '!')
endfunction

function! gitaclue#staged(path, folder) abort
  return s:mark(a:path, a:folder, s:STAGED, 'staged', '+')
endfunction

function! gitaclue#modified(path, folder) abort
  return s:mark(a:path, a:folder, s:MODIFIED, 'modified', 'M')
endfunction

function! gitaclue#untracked(path, folder) abort
  return s:mark(a:path, a:folder, s:UNTRACKED, 'untracked', '?')
endfunction

" ------------------------------------------------------------------- netrw

function! s:style(buffer) abort
  " In two pieces: :Tuner would take it for an option of this plugin.
  let name = 'netrw_' . 'liststyle'
  return getwinvar(bufwinnr(a:buffer), name, get(g:, name, 0))
endfunction

" The folder that a netrw buffer shows. In the tree style, b:netrw_curdir is
" the last folder that was opened in it.
function! s:top(buffer) abort
  let top = s:style(a:buffer) == 3 ? getwinvar(bufwinnr(a:buffer), 'netrw_treetop', '') : ''
  return s:clean(top ==# '' ? getbufvar(a:buffer, 'netrw_curdir', '/') : top)
endfunction

" [path, is a folder] for each line that is one: {line: ...}. For the thin,
" long and tree styles; the wide one has several files on a line.
function! s:netrw_items(buffer) abort
  let style = s:style(a:buffer)
  let top = s:top(a:buffer)
  let items = {}
  if style == 2
    return items
  endif
  let dirs = [top]
  let number = 0
  for line in getbufline(a:buffer, 1, '$')
    let number += 1
    let depth = 0
    if line =~# '^"' || line =~# '^\s*$' || line =~# '^\.\.\=/'
      continue
    endif
    if style == 3
      let bars = matchstr(line, '^\%([|x\u2502] \)*')
      let depth = strchars(bars) / 2
      let line = strpart(line, strlen(bars))
      if !depth || line =~# '^\.\.\=/'
        continue
      endif
      let dirs = dirs[0 : depth - 1]
    elseif style == 1
      let line = substitute(line, '\s\{2,}.*$', '', '')
      let line = substitute(line, '\t.*$', '', '')
    endif
    " A mark for a link, a program...
    let line = substitute(line, '\s*\t *-->.*$', '', '')
    let folder = line =~# '/$'
    let name = substitute(line, '[/*@=|]$', '', '')
    let path = s:join(dirs[-1], name)
    if !folder && getftype(path) ==# '' && getftype(s:join(dirs[-1], line)) !=# ''
      let path = s:join(dirs[-1], line)
    endif
    let items[number] = [path, folder]
    if style == 3 && folder
      call add(dirs, path)
    endif
  endfor
  return items
endfunction

function! s:sign(flags) abort
  let marks = ''
  let group = ''
  for [flag, name, default] in [[s:CONFLICT, 'conflict', '!'], [s:STAGED, 'staged', '+'],
        \ [s:MODIFIED, 'modified', 'M'], [s:UNTRACKED, 'untracked', '?']]
    let mark = s:opt(name, default)
    if and(a:flags, flag) && mark !=# ''
      let marks .= strpart(mark, 0, 1)
      " The staged color only when there is nothing else to do.
      if group ==# '' || group ==# 'staged'
        let group = name
      endif
    endif
  endfor
  let marks = strpart(marks, 0, 2)
  if marks !~# '^[\x21-\x7e]\+$' || marks =~# '[|"\\]'
    return ''
  endif
  let name = 'GitAClue' . and(a:flags, 15)
  execute 'sign define ' . name . ' text=' . marks . ' texthl=GitAClue' . toupper(group[0]) . group[1:]
  return name
endfunction

function! s:clear_signs(buffer) abort
  for id in bufexists(a:buffer) ? get(s:signs, a:buffer, []) : []
    execute 'silent! sign unplace ' . id . ' buffer=' . a:buffer
  endfor
  let s:signs[a:buffer] = []
endfunction

function! s:netrw() abort
  for buffer in s:netrw_buffers()
    call s:clear_signs(buffer)
    for [line, item] in items(s:netrw_items(buffer))
      let flags = s:flags(item[0], item[1])
      let name = flags ? s:sign(flags) : ''
      if name !=# ''
        execute 'sign place ' . s:next_id . ' line=' . line . ' name=' . name . ' buffer=' . buffer
        call add(s:signs[buffer], s:next_id)
        let s:next_id += 1
      endif
    endfor
  endfor
endfunction

" netrw shows another folder, or the same one again.
function! s:netrw_changed() abort
  if &filetype ==# 'netrw' && s:opt('netrw', 1)
    call s:soon(1)
    call s:draw_soon(50)
  endif
endfunction

" ------------------------------------------------------------------ on, off

function! gitaclue#start() abort
  if !s:opt('enabled', 1) || !executable('git')
    return
  endif
  let s:on = 1
  augroup gitaclue
    autocmd!
    autocmd BufWritePost,FileChangedShellPost,FocusGained,ShellCmdPost,TabEnter * call s:soon(1)
    autocmd User BranchManagerChanged call s:soon(1)
    autocmd CursorHold * call s:rest()
    autocmd FileType netrw call s:netrw_changed()
    autocmd BufEnter,TextChanged * call s:netrw_changed()
  augroup END
  call s:soon(1)
endfunction

function! s:stop() abort
  let s:on = 0
  augroup gitaclue
    autocmd!
  augroup END
  for buffer in keys(s:signs)
    call s:clear_signs(str2nr(buffer))
  endfor
  let [s:repos, s:plain, s:signs, s:queue, s:last] = [{}, {}, {}, [], ['', 0]]
endfunction

" Take the options into account again, and ask Git again.
function! gitaclue#refresh(...) abort
  call s:stop()
  call gitaclue#start()
  call s:draw_soon(0)
endfunction

" :GitAClue
function! gitaclue#toggle() abort
  let g:gitaclue_enabled = !s:on
  call gitaclue#refresh()
  if g:gitaclue_enabled && !s:on
    echohl WarningMsg
    echo 'GitAClue: git is not installed'
    echohl None
  endif
endfunction

" The marks of a path, such as "+M", for another plugin.
function! gitaclue#status(path) abort
  let folder = isdirectory(a:path)
  if s:on
    call s:want(s:clean(folder ? a:path : fnamemodify(a:path, ':h')))
  endif
  return gitaclue#conflict(a:path, folder) . gitaclue#staged(a:path, folder)
        \ . gitaclue#modified(a:path, folder) . gitaclue#untracked(a:path, folder)
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
