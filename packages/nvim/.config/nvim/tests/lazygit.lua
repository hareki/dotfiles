-- features.git.snacks-nvim.lazygit's <A-g> toggle and edit entry point, with a stand-in lazygit
-- logging its arguments: the one instance it keeps, the file it preselects, the full-screen panel
-- it hides first and the window an edit from it lands in

local t = require('tests.lib.helpers')
local terminals = require('core.snacks-nvim.terminals')
local lazygit = require('features.git.snacks-nvim.lazygit')

t.test('<A-g> starts lazygit on the current file, in a full-screen panel', function()
  local lazygit_terminal, started_with = t.lazygit()
  local path = vim.api.nvim_buf_get_name(t.file('current.txt', { 'text' }))

  t.press('<A-g>')
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  t.eq(started_with(), { '--file', path }, 'the arguments')
  t.eq(terminals.visible(), terminal, 'the full-screen panel up')
  t.eq(vim.api.nvim_get_current_win(), terminal.win, 'the window in focus')
end)

t.test('<A-g> again hides it, and once more shows that same lazygit', function()
  local lazygit_terminal = t.lazygit()
  local code_win = vim.api.nvim_get_current_win()
  t.file('again.txt', { 'text' })

  t.press('<A-g>')
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  local buf = t.ok(terminal.buf, 'no terminal buffer')

  t.press('<A-g>')
  t.ok(not terminal:valid(), 'the panel shows after the second press')
  t.eq(vim.api.nvim_buf_is_valid(buf), true, 'the terminal buffer after the second press')
  t.eq(vim.api.nvim_get_current_win(), code_win, 'the window in focus')

  -- From another file too: Snacks keys an instance on its command, --file included
  t.file('other.txt', { 'text' })
  t.press('<A-g>')
  t.eq(lazygit_terminal(), terminal, 'the terminal after the third press')
  t.ok(terminal:valid(), 'the panel hidden after the third press')
  t.eq(terminal.buf, buf, 'the buffer after the third press')
  t.eq(#Snacks.terminal.list(), 1, 'the terminals')
end)

t.test('<A-g> from a buffer with no file preselects the file focused last', function()
  local _, started_with = t.lazygit()
  local path = vim.api.nvim_buf_get_name(t.file('last.txt', { 'text' }))
  t.buffer()

  t.press('<A-g>')
  t.eq(started_with(), { '--file', path })
end)

t.test('<A-g> hides the full-screen panel up before it shows', function()
  local lazygit_terminal = t.lazygit()
  t.file('panels.txt', { 'text' })
  local other = t.panel()
  t.eq(terminals.visible(), other, 'the panel up before the press')

  t.press('<A-g>')
  local terminal = t.ok(lazygit_terminal(), 'no lazygit terminal')
  t.ok(not other:valid(), 'the other panel shows')
  t.eq(terminals.visible(), terminal, 'the panel up after the press')
end)

t.test("lazygit's edit lands in the window the panel opened from, not nvim's top-left", function()
  t.tab()
  local lazygit_terminal = t.lazygit()
  local path = t.write('edited.txt', { '1', '2', '3', '4', '5' })
  t.cleanup(function()
    vim.api.nvim_buf_delete(vim.fn.bufadd(path), { force = true })
  end)
  t.file('code.txt', { 'text' })
  vim.cmd('belowright vsplit')
  local code_win = vim.api.nvim_get_current_win()

  t.press('<A-g>')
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
