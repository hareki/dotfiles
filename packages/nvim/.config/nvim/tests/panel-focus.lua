-- The Snacks terminals: the window a full-screen panel gets, and focus from them (window moves at
-- an edge or in a full-screen panel go to the next Rex pane, the float hides once a normal window
-- or its panel has focus, hide_others keeps one up)

local t = require('tests.lib.helpers')
local terminals = require('core.snacks-nvim.terminals')
local lazy = require('lazy')

-- The move keys are lazy.nvim's stubs until the feature loads
lazy.load({ plugins = { 'window-navigation' } })

--- Close the terminals the running test opened when it ends
local function close_terminals_after()
  t.cleanup(function()
    for _, terminal in ipairs(Snacks.terminal.list()) do
      terminal:close()
    end
  end)
end

--- Press `<A-t>`, with a shell that starts at once
--- @return snacks.win
local function open_floating_terminal()
  close_terminals_after()
  t.set(vim.o, 'shell', '/bin/sh')
  t.map_callback('n', '<A-t>')()

  local win = vim.api.nvim_get_current_win()
  for _, terminal in ipairs(Snacks.terminal.list()) do
    if terminal.win == win then
      return terminal
    end
  end
  error('no terminal opened')
end

--- Split the editor in two, focus on the right window
--- @return integer left
--- @return integer right
local function split()
  local left = vim.api.nvim_get_current_win()
  vim.cmd.vsplit()
  local right = vim.api.nvim_get_current_win()
  t.cleanup(function()
    vim.api.nvim_win_close(right, true)
  end)
  return left, right
end

--- Record the Rex commands sent until the test ends, running none
--- @return string[][] commands
local function spy_rex()
  local system = vim.system
  local commands = {}
  t.set(vim, 'system', function(cmd, ...)
    if cmd[1] ~= 'rex' then
      return system(cmd, ...)
    end
    commands[#commands + 1] = cmd
  end)
  return commands
end

t.test('a full-screen panel takes the whole editor, statusline included, in focus', function()
  local panel = t.panel()

  t.eq(vim.api.nvim_get_current_win(), panel.win, 'the window in focus')
  local config = vim.api.nvim_win_get_config(panel.win)
  t.eq({
    position = vim.api.nvim_win_get_position(panel.win),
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

t.test('a move key goes to the window on that side', function()
  local left, right = split()

  t.map_callback('n', '<A-m>')()
  t.eq(vim.api.nvim_get_current_win(), left, '<A-m>')
  t.map_callback('n', '<A-i>')()
  t.eq(vim.api.nvim_get_current_win(), right, '<A-i>')
end)

t.test('inside Rex, a move key at the edge goes on to the next pane', function()
  local left, right = split()
  local commands = spy_rex()
  t.set(vim.env, 'REX_BLOCK', 'block:test')

  t.map_callback('n', '<A-m>')()
  t.eq(vim.api.nvim_get_current_win(), left, 'the focused window')
  t.eq(commands, {}, 'Rex commands between two windows')

  t.map_callback('n', '<A-m>')()
  t.map_callback('n', '<A-n>')()
  t.map_callback('n', '<A-e>')()
  t.eq(vim.api.nvim_get_current_win(), left, 'the focused window at the edge')
  t.eq(commands, {
    { 'rex', 'focus', 'left' },
    { 'rex', 'focus', 'down' },
    { 'rex', 'focus', 'up' },
  }, 'Rex commands')

  t.map_callback('n', '<A-i>')()
  t.eq(vim.api.nvim_get_current_win(), right, 'the focused window after a move back')
  t.eq(#commands, 3, 'Rex commands after a move back')
end)

t.test('outside Rex, a move key keeps a full-screen panel focused', function()
  split()
  local panel = t.panel()
  local commands = spy_rex()

  t.map_callback('t', '<A-m>')()
  t.eq(vim.api.nvim_get_current_win(), panel.win, 'the focused window')
  t.eq(commands, {}, 'Rex commands')
end)

t.test('inside Rex, a move key takes a full-screen panel straight to the next pane', function()
  split()
  local panel = t.panel()
  local commands = spy_rex()
  t.set(vim.env, 'REX_BLOCK', 'block:test')

  t.map_callback('t', '<A-m>')()
  t.map_callback('t', '<A-n>')()
  t.map_callback('t', '<A-e>')()
  t.map_callback('t', '<A-i>')()

  t.eq(vim.api.nvim_get_current_win(), panel.win, 'the focused window')
  t.eq(commands, {
    { 'rex', 'focus', 'left' },
    { 'rex', 'focus', 'down' },
    { 'rex', 'focus', 'up' },
    { 'rex', 'focus', 'right' },
  }, 'Rex commands')
end)

t.test('the floating terminal hides once a move key lands in a normal window', function()
  local win = vim.api.nvim_get_current_win()
  local terminal = open_floating_terminal()
  t.eq(vim.api.nvim_get_current_win(), terminal.win, 'the terminal has focus')

  t.map_callback('t', '<A-m>')()
  t.eq(vim.api.nvim_get_current_win(), win, 'the focused window')
  t.wait_for(function()
    return not terminal:valid()
  end, 'the terminal to hide')
  t.ok(terminal:buf_valid(), 'its buffer lives on')

  t.map_callback('n', '<A-t>')()
  t.ok(terminal:valid(), '<A-t> shows it again')
  vim.api.nvim_set_current_win(win)
  t.wait_for(function()
    return not terminal:valid()
  end, 'the reshown terminal to hide')
end)

t.test('the floating terminal stays under another float', function()
  local terminal = open_floating_terminal()

  local float = t.float(true)
  t.settle()
  t.ok(terminal:valid(), 'the terminal still shows')

  vim.api.nvim_win_close(float, true)
  t.settle()
  t.eq(vim.api.nvim_get_current_win(), terminal.win, 'focus is back in the terminal')
end)

t.test('over a full-screen panel, a move key lands on the panel and hides the terminal', function()
  split()
  local panel = t.panel()
  local terminal = open_floating_terminal()
  local commands = spy_rex()
  t.set(vim.env, 'REX_BLOCK', 'block:test')

  t.map_callback('t', '<A-i>')()
  t.eq(vim.api.nvim_get_current_win(), panel.win, 'the focused window')
  t.eq(commands, {}, 'Rex commands')
  t.wait_for(function()
    return not terminal:valid()
  end, 'the terminal to hide')

  t.map_callback('t', '<A-i>')()
  t.eq(commands, { { 'rex', 'focus', 'right' } }, 'the next move')
end)

t.test('the floating terminal stays under a full-screen panel opened over it', function()
  local terminal = open_floating_terminal()
  local panel = t.panel()
  t.settle()
  t.ok(terminal:valid(), 'the terminal still shows')

  panel:close()
  t.settle()
  t.eq(vim.api.nvim_get_current_win(), terminal.win, 'focus is back in the terminal')
end)

t.test('a full-screen panel stays when a normal window takes focus', function()
  local win = vim.api.nvim_get_current_win()
  local panel = t.panel()

  vim.api.nvim_set_current_win(win)
  t.settle()
  t.ok(panel:valid(), 'the panel still shows')
end)

t.test('hide_others hides every full-screen panel but the one about to toggle', function()
  local first = t.panel(1)
  local second = t.panel(2)
  t.ok(first:valid(), 'the first panel hid under the second')

  terminals.hide_others(second.buf)
  t.ok(not first:valid(), 'the other panel still shows')
  t.ok(first:buf_valid(), 'its buffer lives on')
  t.eq(terminals.visible(), second, 'the panel up')

  -- The documented no-op: with its own panel up, no other can be
  terminals.hide_others(second.buf)
  t.eq(terminals.visible(), second, 'the panel up after a second call')

  terminals.hide_others(nil)
  t.eq(terminals.visible(), nil, 'the panel up once none is about to toggle')
end)

t.test('hide_others leaves the floating terminal', function()
  local terminal = open_floating_terminal()

  terminals.hide_others(nil)
  t.ok(terminal:valid(), 'the terminal hid')
end)
