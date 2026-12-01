-- features.ai.claudecode-nvim.pane-title: the Rex pane takes the agent's title while the panel
-- shows, and Rex's own name for it back once the panel hides, unless the pane has a name of its own

local t = require('tests.lib.helpers')
local pane_title = require('features.ai.claudecode-nvim.pane-title')

local BLOCK = 'block:01a22f7d-4a21-7bd3-b244-c3a2a81b81fb'

--- As inside a Rex pane labelled `label`, with a rex CLI that answers for it; when the test ends
--- the module gives back what it took, before the spies go
--- @param label string
--- @return string[] sent Each nvim_ui_send call's sequence
--- @return string[][] calls Each rex call's arguments
local function in_rex(label)
  t.set(vim.env, 'REX_BLOCK', BLOCK)
  local sent = {}
  t.set(vim.api, 'nvim_ui_send', function(sequence)
    sent[#sent + 1] = sequence
  end)

  local calls = {}
  t.set(vim, 'system', function(cmd, _, on_exit)
    calls[#calls + 1] = cmd
    on_exit({ code = 0, stdout = vim.json.encode({ block = { block_id = BLOCK, label = label } }) })
  end)
  t.cleanup(pane_title.release)
  return sent, calls
end

--- A stand-in panel until the test ends: a focused float claudecode.nvim takes for its terminal
--- @return integer win
local function open_panel()
  local win, buf = t.float(true)
  t.set(package.loaded, 'claudecode.terminal', {
    get_active_terminal_bufnr = function()
      return buf
    end,
  })
  return win
end

--- The way claudecode.nvim toggles its float off: hidden in place, focus back on the code
--- @param win integer
--- @param code_win integer
local function hide_panel(win, code_win)
  vim.api.nvim_win_set_config(win, { hide = true })
  vim.api.nvim_set_current_win(code_win)
end

--- @param title string
--- @return string
local function osc(title)
  return string.format('\27]2;%s\27\\', title)
end

t.test('an unnamed pane takes the title while the panel shows, cleared once it hides', function()
  local sent = in_rex('shell')
  local code_win = vim.api.nvim_get_current_win()
  local win = open_panel()
  t.wait_for(function()
    return #sent == 1
  end, 'the title')
  t.eq(sent[1], osc('Claude Code'))

  hide_panel(win, code_win)
  t.wait_for(function()
    return #sent == 2
  end, 'the title cleared')
  t.eq(sent[2], osc(''))

  vim.api.nvim_win_set_config(win, { hide = false })
  vim.api.nvim_set_current_win(win)
  t.wait_for(function()
    return #sent == 3
  end, 'the title again')
  t.eq(sent[3], osc('Claude Code'))
end)

t.test('the title clears when the panel closes while unfocused', function()
  local sent = in_rex('shell')
  local code_win = vim.api.nvim_get_current_win()
  local win = open_panel()
  t.wait_for(function()
    return #sent == 1
  end, 'the title')

  vim.api.nvim_set_current_win(code_win)
  t.settle()
  vim.api.nvim_win_close(win, true)
  t.wait_for(function()
    return #sent == 2
  end, 'the title cleared')
  t.eq(sent[2], osc(''))
end)

t.test('a pane whose name was cleared counts as unnamed', function()
  local sent = in_rex('Block ' .. BLOCK:sub(-8))
  open_panel()
  t.wait_for(function()
    return #sent == 1
  end, 'the title')
end)

t.test('a named pane keeps its title', function()
  local sent, calls = in_rex('My Pane')
  local code_win = vim.api.nvim_get_current_win()
  local win = open_panel()
  t.wait_for(function()
    return #calls == 1
  end, 'the label read')
  hide_panel(win, code_win)
  t.settle()

  t.eq(sent, {})
end)

t.test('a panel hidden before the CLI answers leaves the title alone', function()
  local sent = in_rex('shell')
  local pending = {}
  t.set(vim, 'system', function(_, _, on_exit)
    pending[#pending + 1] = on_exit
  end)
  local code_win = vim.api.nvim_get_current_win()
  local win = open_panel()
  t.wait_for(function()
    return #pending == 1
  end, 'the label read')

  hide_panel(win, code_win)
  t.settle()
  pending[1]({
    code = 0,
    stdout = vim.json.encode({ block = { block_id = BLOCK, label = 'shell' } }),
  })
  t.settle()

  t.eq(sent, {})
end)

t.test('outside a Rex pane nothing is asked or sent', function()
  local sent, calls = in_rex('shell')
  t.set(vim.env, 'REX_BLOCK', nil)
  open_panel()
  t.settle()

  t.eq(calls, {})
  t.eq(sent, {})
end)
