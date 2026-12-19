-- features.ai.claudecode-nvim's <A-a> toggle, on a stand-in Claude: the full-screen panel it starts
-- the agent in, hidden in place with focus back on the code, and the panel it hides first

local t = require('tests.lib.helpers')
local terminals = require('core.snacks-nvim.terminals')
local panel = require('features.ai.claudecode-nvim.panel')

t.test('<A-a> starts the agent in a full-screen panel', function()
  local started = t.claude()
  t.press('<A-a>')
  t.eq(started(1).args, {}, 'the arguments')

  local terminal = t.ok(terminals.visible(), 'no full-screen panel up')
  t.eq(terminal.buf, panel.buf(), 'the panel up')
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

t.test('<A-a> again hides it, focus back on the code, and once more shows that Claude', function()
  local started = t.claude()
  local code_win = vim.api.nvim_get_current_win()
  t.press('<A-a>')
  local pid = started(1).pid
  local win = vim.api.nvim_get_current_win()

  t.press('<A-a>')
  t.eq(vim.api.nvim_win_get_config(win).hide, true, 'its window hidden in place')
  t.eq(vim.api.nvim_get_current_win(), code_win, 'the window in focus after the second press')
  t.eq(terminals.visible(), nil, 'the full-screen panel up after the second press')

  t.press('<A-a>')
  t.eq(vim.api.nvim_win_get_config(win).hide, false, 'its window shown again')
  t.eq(vim.api.nvim_get_current_win(), win, 'the window in focus after the third press')
  t.ok(panel.runs(pid), 'the panel runs another Claude')
end)

t.test('<A-a> hides the full-screen panel up before it shows', function()
  t.claude()
  local other = Snacks.terminal.open(
    { 'sleep', '1000' },
    { win = terminals.win_config({ position = 'float' }) }
  )
  t.cleanup(function()
    other:close()
  end)
  t.eq(terminals.visible(), other, 'the panel up before the press')

  t.press('<A-a>')
  t.ok(not other:valid(), 'the other panel shows')
  t.eq(t.ok(terminals.visible()).buf, panel.buf(), 'the panel up after the press')
end)
