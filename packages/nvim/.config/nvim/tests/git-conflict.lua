-- features.git.git-conflict-nvim.utils: what GitConflictDetected and GitConflictResolved set up
-- and undo on a buffer, as the git-conflict.nvim fork fires them on a real merge's conflicts, and
-- what the statusline reads

local t = require('tests.lib.helpers')
local codediff_utils = require('features.git.codediff-nvim.utils')
local git_conflict = require('features.git.git-conflict-nvim.utils')
local lazy = require('lazy')

local CWD = assert(vim.uv.cwd())
local CONFLICT_WINHL =
  'DocumentHighlight:GitConflictDocumentHighlight,GitSignsCurrentLineBlame:GitConflictBlame'
local UNMERGED_ICON = Conf.icons.git.UNMERGED

-- A file per test, each left conflicted by one merge in zdiff3, the style the dotfiles' git config
-- sets: line 1 is 'before', lines 2 to 8 the conflict (<<<<<<<, ours, |||||||, base, =======,
-- theirs, >>>>>>>), line 9 'after'
local FILES = {
  'plain.txt',
  'cursor.txt',
  'redirects.txt',
  'background.txt',
  'handover.txt',
  'deleted.txt',
  'colors.lua',
  'uncolored.txt',
  'status.txt',
  'separators.txt',
  'separators-merge.txt',
  'float.txt',
  'swap.txt',
}
local INSIDE_LINE = 3
local AFTER_LINE = 9

--- @param args string[]
--- @param code? integer The exit code that means success, 0 by default
local function git(args, code)
  local cmd = vim.list_extend({ 'git', '-c', 'user.name=test', '-c', 'user.email=test@test' }, args)
  local result = vim.system(cmd, { cwd = CWD, text = true }):wait()
  assert(result.code == (code or 0), table.concat(cmd, ' ') .. ': ' .. result.stderr)
end

--- @param middle string Every file's middle line
local function write_files(middle)
  for _, name in ipairs(FILES) do
    vim.fn.writefile({ 'before', middle, 'after' }, vim.fs.joinpath(CWD, name))
  end
end

write_files('base')
git({ 'init', '-q' })
git({ 'add', '.' })
git({ 'commit', '-q', '-m', 'base' })
git({ 'checkout', '-q', '-b', 'theirs' })
write_files('theirs')
git({ 'commit', '-q', '-am', 'theirs' })
git({ 'checkout', '-q', '-' })
write_files('ours')
git({ 'commit', '-q', '-am', 'ours' })
-- Exit code 1: the merge stopped on the conflicts
git({ '-c', 'merge.conflictStyle=zdiff3', 'merge', '-q', 'theirs' }, 1)
-- And one in git's default style, where ======= follows ours
git({ 'checkout', '--conflict=merge', '--', 'separators-merge.txt' })

-- Its config runs utils.setup(); the plugin lists the unmerged files when a buffer is read
lazy.load({ plugins = { 'git-conflict.nvim' } })
local plugin = require('git-conflict')

--- Edit `name`, one of FILES, wiped when the test ends
--- @param name string
--- @return integer buf
local function edit(name)
  vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(CWD, name)))
  local buf = vim.api.nvim_get_current_buf()
  t.cleanup(function()
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end)
  return buf
end

--- Redraw until `done` holds: the plugin parses a changed buffer when a window draws it (in a
--- decoration provider), and fires Detected or Resolved on every parse
--- @param done fun(): boolean
--- @param msg string
local function redraw_until(done, msg)
  t.wait_for(function()
    vim.cmd.redraw({ bang = true })
    return done()
  end, msg)
end

--- @param buf integer
local function detected(buf)
  redraw_until(function()
    return git_conflict.is_conflicted(buf)
  end, 'GitConflictDetected')
end

--- Run `change`, then redraw until the plugin fires `pattern` for `buf`
--- @param pattern 'GitConflictDetected' | 'GitConflictResolved'
--- @param buf integer
--- @param change fun()
local function reparse(pattern, buf, change)
  local fired = false
  local autocmd = vim.api.nvim_create_autocmd('User', {
    pattern = pattern,
    callback = function(event)
      fired = fired or event.data.buf == buf
    end,
  })
  t.cleanup(function()
    vim.api.nvim_del_autocmd(autocmd)
  end)

  change()
  redraw_until(function()
    return fired
  end, pattern)
end

--- Choose ours in the conflict of `buf`, current or not, as its <leader>co does: the plugin
--- replaces the conflict's lines, parses them and fires Resolved
--- @param buf integer
local function resolve(buf)
  vim.api.nvim_buf_call(buf, function()
    vim.api.nvim_win_set_cursor(0, { INSIDE_LINE, 0 })
    plugin.choose('ours')
  end)
end

--- @param buf integer
--- @param lhs string
--- @return string? rhs nil when the buffer has no map on lhs
local function buf_rhs(buf, lhs)
  local map = t.keymap('n', lhs, buf)
  return map and map.rhs
end

--- @param buf integer
--- @return boolean
local function diagnostics_on(buf)
  return vim.diagnostic.is_enabled({ bufnr = buf })
end

--- Move the cursor of the current window the way a user does, firing CursorMoved
--- @param line integer
local function move_to(line)
  vim.api.nvim_win_set_cursor(0, { line, 0 })
  vim.api.nvim_exec_autocmds('CursorMoved', { buf = vim.api.nvim_get_current_buf() })
end

--- Focus a new split on another buffer, closed with that buffer when the test ends
--- @return integer win
local function split_other()
  local buf = vim.api.nvim_create_buf(true, false)
  local win = vim.api.nvim_open_win(buf, false, { split = 'below' })
  vim.api.nvim_set_current_win(win)
  t.cleanup(function()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
    vim.api.nvim_buf_delete(buf, { force = true })
  end)
  return win
end

--- Wait for the statusline to show `text`, or to drop it
--- @param text string
--- @param shown boolean
--- @param msg string
local function await_statusline(text, shown, msg)
  t.wait_for(function()
    return (t.statusline():find(text, 1, true) ~= nil) == shown
  end, msg)
end

t.test('Detected maps the conflict keys and pauses diagnostics; Resolved undoes both', function()
  t.eq(package.loaded['colorizer'], nil, 'colorizer loaded before the test')
  local buf = edit('plain.txt')
  t.eq(git_conflict.is_conflicted(buf), false, 'conflicted before Detected')

  detected(buf)
  t.eq(buf_rhs(buf, '<leader>co'), '<Plug>(git-conflict-ours)', '<leader>co')
  t.eq(buf_rhs(buf, ']x'), '<Plug>(git-conflict-next-conflict)', ']x')
  t.eq(t.keymap('n', '<leader>ct', buf).desc, 'Git Conflict: Choose Theirs', 'a desc')
  t.eq(diagnostics_on(buf), false, 'diagnostics after Detected')

  resolve(buf)
  t.eq(git_conflict.is_conflicted(buf), false, 'conflicted after Resolved')
  t.eq(buf_rhs(buf, '<leader>co'), nil, '<leader>co after Resolved')
  t.eq(buf_rhs(buf, ']x'), nil, ']x after Resolved')
  t.eq(diagnostics_on(buf), true, 'diagnostics after Resolved')
  t.eq(package.loaded['colorizer'], nil, 'colorizer loaded by an unattached buffer')
end)

t.test('the conflict highlights follow the cursor in and out of the region', function()
  local buf = edit('cursor.txt')
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_cursor(win, { INSIDE_LINE, 0 })

  -- Detected sets them on the next tick: the plugin fires it from a decoration provider
  detected(buf)
  t.eq(vim.wo[win].winhighlight, '', 'set inside the event')
  t.wait_for(function()
    return vim.wo[win].winhighlight == CONFLICT_WINHL
  end, 'the highlights on the line inside the region')

  -- The conflict's last mark ends at column 0 of the line after it
  move_to(AFTER_LINE)
  t.eq(vim.wo[win].winhighlight, '', 'on the line after the region')
  move_to(1)
  t.eq(vim.wo[win].winhighlight, '', 'on the line before the region')
  move_to(2)
  t.eq(vim.wo[win].winhighlight, CONFLICT_WINHL, 'on the first line of the region')

  -- A buffer swap in the window takes them off; coming back, nvim restores the cursor after
  -- BufEnter, and the CursorMoved it then fires puts them on
  local other = t.buffer()
  t.eq(vim.wo[win].winhighlight, '', 'with another buffer in the window')
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_exec_autocmds('CursorMoved', { buf = buf })
  t.eq(vim.wo[win].winhighlight, CONFLICT_WINHL, 'back on the conflicted buffer')
  vim.api.nvim_buf_delete(other, { force = true })

  -- Leaving the window takes them off too, and refocusing it puts them back on the next tick
  local split = split_other()
  t.eq(vim.wo[win].winhighlight, '', 'with focus in another window')
  vim.api.nvim_set_current_win(win)
  t.wait_for(function()
    return vim.wo[win].winhighlight == CONFLICT_WINHL
  end, 'the highlights with focus back')

  -- Resolved clears every window showing the buffer
  vim.api.nvim_win_set_buf(split, buf)
  vim.api.nvim_set_current_win(split)
  move_to(INSIDE_LINE)
  t.eq(vim.wo[split].winhighlight, CONFLICT_WINHL, 'a second window showing it')
  resolve(buf)
  t.eq({ vim.wo[win].winhighlight, vim.wo[split].winhighlight }, { '', '' }, 'after Resolved')
end)

t.test('swapped back in, a conflicted buffer gets its highlights with no CursorMoved', function()
  -- Only a main loop fires CursorMoved on its own, so a child nvim on this config runs the swap
  local chan = t.child()
  --- @param code string
  --- @return any
  local function lua(code, ...)
    return vim.rpcrequest(chan, 'nvim_exec_lua', code, { ... })
  end
  local function await_highlights(msg)
    t.wait_for(function()
      return lua('return vim.wo.winhighlight') == CONFLICT_WINHL
    end, msg)
  end

  lua('vim.cmd.edit(...)', vim.fs.joinpath(CWD, 'swap.txt'))
  t.wait_for(function()
    return lua([[
      vim.cmd.redraw({ bang = true })
      return require('features.git.git-conflict-nvim.utils').is_conflicted(0)
    ]])
  end, 'GitConflictDetected in the child', 5000)
  lua('vim.api.nvim_win_set_cursor(0, { ..., 0 })', INSIDE_LINE)
  await_highlights('the highlights inside the conflict')

  -- nvim enters a buffer with the cursor on line 1 and restores it after BufEnter; the main loop
  -- then fires CursorMoved only if it lands off where the last one fired, here the same line and
  -- column in the other buffer
  lua(
    [[
      vim.cmd.enew()
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'a', 'b', 'c' })
      vim.api.nvim_win_set_cursor(0, { ..., 0 })
    ]],
    INSIDE_LINE
  )
  vim.rpcrequest(chan, 'nvim_input', ':b#<CR>')
  await_highlights('the highlights back on the conflicted buffer')
end)

t.test('the conflict highlights stay on across its ||||||| and ======= lines', function()
  for _, name in ipairs({ 'separators.txt', 'separators-merge.txt' }) do
    local buf = edit(name)
    detected(buf)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    for line, text in ipairs(lines) do
      move_to(line)
      t.eq(
        vim.wo.winhighlight == CONFLICT_WINHL,
        line > 1 and line < #lines,
        string.format('%s line %d, %s', name, line, text)
      )
    end
    resolve(buf)
  end
end)

t.test("the conflict highlights keep the window's own redirects", function()
  local buf = edit('redirects.txt')
  local win = vim.api.nvim_get_current_win()
  vim.wo[win].winhighlight = 'Normal:NormalFloat'
  t.cleanup(function()
    vim.wo[win].winhighlight = ''
  end)

  detected(buf)
  move_to(INSIDE_LINE)
  t.eq(vim.wo[win].winhighlight, 'Normal:NormalFloat,' .. CONFLICT_WINHL, 'after a redirect')

  vim.wo[win].winhighlight = vim.wo[win].winhighlight .. ',FloatBorder:Comment'
  move_to(1)
  t.eq(vim.wo[win].winhighlight, 'Normal:NormalFloat,FloatBorder:Comment', 'from between two')
  resolve(buf)
end)

t.test('a float opened from a window with the conflict highlights starts without them', function()
  local buf = edit('float.txt')
  detected(buf)
  move_to(INSIDE_LINE)
  t.eq(vim.wo.winhighlight, CONFLICT_WINHL, 'the window it opens from')

  -- A new window's buffer takes the window options' global values, copied from that window
  local float = t.float()
  t.eq(vim.wo[float].winhighlight, '', 'the float')
  resolve(buf)
end)

t.test('a buffer Detected while another is current gets its highlights on entry', function()
  local buf = edit('background.txt')
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_cursor(win, { INSIDE_LINE, 0 })
  split_other()

  detected(buf)
  t.settle()
  t.eq(vim.wo[win].winhighlight, '', 'the window showing it, out of focus')

  vim.api.nvim_set_current_win(win)
  t.wait_for(function()
    return vim.wo[win].winhighlight == CONFLICT_WINHL
  end, 'the highlights after entering it')
  resolve(buf)
end)

t.test('Resolved deletes only the conflict maps, whatever state the buffer is in', function()
  local buf = edit('handover.txt')
  detected(buf)

  -- codediff's merge view claims a key on the buffer, and in its tab the plugin's cond turns
  -- false, so the plugin fires Resolved
  local in_merge_view = false
  t.set(codediff_utils, 'is_codediff_tab', function()
    return in_merge_view
  end)
  vim.keymap.set('n', '<leader>co', '<Nop>', { buf = buf, desc = 'Merge View Key' })
  reparse('GitConflictResolved', buf, function()
    in_merge_view = true
  end)
  local claimed = t.keymap('n', '<leader>co', buf)
  t.eq(claimed and claimed.desc, 'Merge View Key', "another plugin's map on a conflict key")
  t.eq(buf_rhs(buf, '<leader>ct'), nil, 'a conflict map left after Resolved')
  t.eq(git_conflict.is_conflicted(buf), false, 'conflicted after Resolved')
  t.eq(diagnostics_on(buf), true, 'diagnostics after Resolved')

  -- It hands Detected's map back once it lets go; the plugin's next parse of the merged lines
  -- fires Resolved again
  vim.keymap.set('n', '<leader>co', '<Plug>(git-conflict-ours)', { buf = buf })
  vim.diagnostic.enable(false, { bufnr = buf })
  reparse('GitConflictResolved', buf, function()
    in_merge_view = false
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'merged' })
  end)
  t.eq(buf_rhs(buf, '<leader>co'), nil, 'the handed-back map after a second Resolved')
  t.eq(diagnostics_on(buf), false, 'diagnostics paused by someone else, after a second Resolved')
  vim.diagnostic.enable(true, { bufnr = buf })
end)

t.test(
  ':bdelete between Detected and Resolved: diagnostics back on, a new Detected sets up',
  function()
    local buf = edit('deleted.txt')
    local path = vim.api.nvim_buf_get_name(buf)
    detected(buf)

    vim.cmd.bdelete(buf)
    t.eq(diagnostics_on(buf), true, 'diagnostics after :bdelete')
    t.eq(git_conflict.is_conflicted(buf), false, 'conflicted after :bdelete')

    -- The plugin parses the reloaded lines and fires Detected again
    vim.cmd.edit(vim.fn.fnameescape(path))
    t.eq(vim.api.nvim_get_current_buf(), buf, 'the same buffer, reloaded')
    detected(buf)
    t.eq(
      buf_rhs(buf, '<leader>co'),
      '<Plug>(git-conflict-ours)',
      'the maps after the second Detected'
    )
    t.eq(diagnostics_on(buf), false, 'diagnostics after the second Detected')
    resolve(buf)
  end
)

t.test('colorizer pauses in an attached buffer until Resolved, even when Detected twice', function()
  local buf = edit('colors.lua')
  local colorizer = require('colorizer')
  t.wait_for(function()
    return colorizer.is_buffer_attached(buf)
  end, 'colorizer to attach to the Lua buffer')

  detected(buf)
  t.eq(colorizer.is_buffer_attached(buf), false, 'attached after Detected')
  -- The plugin fires Detected on every parse, as after an edit that keeps the conflict
  reparse('GitConflictDetected', buf, function()
    vim.api.nvim_buf_set_lines(buf, -1, -1, false, { '' })
  end)
  t.eq(colorizer.is_buffer_attached(buf), false, 'attached after the second Detected')

  resolve(buf)
  t.eq(colorizer.is_buffer_attached(buf), true, 'attached after Resolved')
end)

t.test('with colorizer loaded, Resolved leaves a buffer it never served detached', function()
  t.ok(package.loaded['colorizer'], 'colorizer is not loaded')
  local colorizer = require('colorizer')
  local buf = edit('uncolored.txt')
  t.eq(colorizer.is_buffer_attached(buf), false, 'attached before Detected')

  detected(buf)
  resolve(buf)
  t.eq(colorizer.is_buffer_attached(buf), false, 'attached after Resolved')
end)

t.test('the statusline flags the current conflicted buffer, then counts it from another', function()
  local buf = edit('status.txt')
  await_statusline(UNMERGED_ICON, false, 'a statusline without the icon before Detected')

  detected(buf)
  await_statusline(UNMERGED_ICON, true, 'the icon for the current buffer')

  local other = t.file('status-other.txt', { 'clean' })
  await_statusline(UNMERGED_ICON .. ' 1', true, 'the count of other conflicted buffers')

  resolve(buf)
  await_statusline(UNMERGED_ICON, false, 'the icon to go after Resolved')
  vim.api.nvim_buf_delete(other, { force = true })
end)
