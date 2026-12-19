-- features.git.snacks-nvim.lazygit's <A-g> toggle and edit entry point, with a stand-in lazygit
-- logging its arguments: the one instance it keeps, the file it preselects, the full-screen panel
-- it hides first and the window an edit from it lands in

local t = require('tests.lib.helpers')
local terminals = require('core.snacks-nvim.terminals')
local lazygit = require('features.git.snacks-nvim.lazygit')

local BIN = vim.fs.joinpath(vim.uv.cwd(), 'bin')
-- Where the stand-in writes its arguments, one per line: the terminal would wrap a long path
local ARGS = vim.fs.joinpath(vim.uv.cwd(), 'lazygit-args')
vim.fn.mkdir(BIN, 'p')
vim.fn.writefile({
  '#!/bin/sh',
  string.format('printf "%%s\\n" "$@" > %s', vim.fn.shellescape(ARGS .. '.tmp')),
  string.format('mv %s %s', vim.fn.shellescape(ARGS .. '.tmp'), vim.fn.shellescape(ARGS)),
  'exec sleep 1000',
}, vim.fs.joinpath(BIN, 'lazygit'))
vim.fn.setfperm(vim.fs.joinpath(BIN, 'lazygit'), 'rwxr-xr-x')

--- Put the stand-in first on the PATH, and close the terminals the test opened when it ends
local function stand_in()
  t.set(vim.env, 'PATH', BIN .. ':' .. vim.env.PATH)
  t.cleanup(function()
    for _, terminal in ipairs(Snacks.terminal.list()) do
      terminal:close()
    end
    vim.fn.delete(ARGS)
  end)
end

--- @return snacks.win?
local function lazygit_terminal()
  for _, terminal in ipairs(Snacks.terminal.list()) do
    if vim.b[terminal.buf].snacks_terminal.cmd[1] == 'lazygit' then
      return terminal
    end
  end
end

--- Press <A-g>, in Terminal mode as a panel would be, or Normal mode from the code
local function press()
  t.map_callback(vim.bo.buftype == 'terminal' and 't' or 'n', '<A-g>')()
end

--- The arguments the stand-in started with, once it has
--- @return string[]
local function started_with()
  t.wait_for(function()
    return vim.uv.fs_stat(ARGS) ~= nil
  end, 'the stand-in to start')
  return vim.fn.readfile(ARGS)
end

t.test('<A-g> starts lazygit on the current file, in a full-screen panel', function()
  stand_in()
  local path = vim.api.nvim_buf_get_name(t.file('current.txt', { 'text' }))

  press()
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  t.eq(started_with(), { '--file', path }, 'the arguments')
  t.eq(terminals.visible(), terminal, 'the full-screen panel up')
  t.eq(vim.api.nvim_get_current_win(), terminal.win, 'the window in focus')
  local config = vim.api.nvim_win_get_config(terminal.win)
  t.eq({
    position = vim.api.nvim_win_get_position(terminal.win),
    width = config.width,
    height = config.height,
    border = config.border,
    title = config.title,
  }, {
    position = { 0, 0 },
    width = vim.o.columns,
    height = vim.o.lines,
    border = 'none',
  }, 'the window: the whole editor, statusline included, without a border or title')
end)

t.test('<A-g> again hides it, and once more shows that same lazygit', function()
  stand_in()
  local code_win = vim.api.nvim_get_current_win()
  t.file('again.txt', { 'text' })

  press()
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  local buf = t.ok(terminal.buf, 'no terminal buffer')
  started_with()

  press()
  t.ok(not terminal:valid(), 'the panel shows after the second press')
  t.eq(vim.api.nvim_buf_is_valid(buf), true, 'the terminal buffer after the second press')
  t.eq(vim.api.nvim_get_current_win(), code_win, 'the window in focus')

  -- From another file too: Snacks keys an instance on its command, --file included
  t.file('other.txt', { 'text' })
  press()
  t.eq(lazygit_terminal(), terminal, 'the terminal after the third press')
  t.ok(terminal:valid(), 'the panel hidden after the third press')
  t.eq(terminal.buf, buf, 'the buffer after the third press')
  t.eq(#Snacks.terminal.list(), 1, 'the terminals')
end)

t.test('<A-g> from a buffer with no file preselects the file focused last', function()
  stand_in()
  local path = vim.api.nvim_buf_get_name(t.file('last.txt', { 'text' }))
  t.buffer()

  press()
  t.eq(started_with(), { '--file', path })
end)

t.test('<A-g> hides the full-screen panel up before it shows', function()
  stand_in()
  t.file('panels.txt', { 'text' })
  local other = Snacks.terminal.open(
    { 'sleep', '1000' },
    { win = terminals.win_config({ position = 'float' }) }
  )
  t.eq(terminals.visible(), other, 'the panel up before the press')

  press()
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  t.ok(not other:valid(), 'the other panel shows')
  t.eq(terminals.visible(), terminal, 'the panel up after the press')
end)

t.test("lazygit's edit lands in the window the panel opened from, not nvim's top-left", function()
  t.tab()
  stand_in()
  local path = t.write('edited.txt', { '1', '2', '3', '4', '5' })
  t.cleanup(function()
    vim.api.nvim_buf_delete(vim.fn.bufadd(path), { force = true })
  end)
  t.file('code.txt', { 'text' })
  vim.cmd('belowright vsplit')
  local code_win = vim.api.nvim_get_current_win()

  press()
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  -- A float that came and went over the panel, as the floating terminal toggled there does, leaves
  -- no previous window, so closing the panel lands on the top-left one
  local float = t.float(true)
  vim.api.nvim_set_current_win(terminal.win)
  vim.api.nvim_win_close(float, true)

  -- The call lazygit's edit command makes over --remote-expr (tests/entry-points.lua runs it)
  lazygit.remote_edit(3, { path })
  t.ok(not terminal:valid(), 'the panel shows')
  t.eq(vim.api.nvim_get_current_win(), code_win, 'the window in focus')
  t.eq(vim.api.nvim_buf_get_name(0), path, 'the file in it')
  t.eq(vim.api.nvim_win_get_cursor(0)[1], 3, 'the line')
end)
