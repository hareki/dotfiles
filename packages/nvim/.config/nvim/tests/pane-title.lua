-- core.snacks-nvim.pane-title: the Rex pane takes the title of the full-screen panel up, and Rex's
-- own name for it back once none is, unless the pane has a name of its own. The rules run on plain
-- panels; each real panel (Lazygit's, the agent's) checks its title and its own way of leaving

local t = require('tests.lib.helpers')
local pane_title = require('core.snacks-nvim.pane-title')
local terminals = require('core.snacks-nvim.terminals')

local BLOCK = 'block:01a22f7d-4a21-7bd3-b244-c3a2a81b81fb'

--- The rex CLI's answer to `block inspect` for a pane labelled `label`
--- @param label string
--- @return vim.SystemCompleted
local function answer(label)
  return { code = 0, stdout = vim.json.encode({ block = { block_id = BLOCK, label = label } }) }
end

--- Fake the rex CLI until the test ends, running every other command
--- @param fake fun(cmd: string[], on_exit: fun(result: vim.SystemCompleted))
local function fake_rex(fake)
  local system = vim.system
  t.set(vim, 'system', function(cmd, opts, on_exit)
    if cmd[1] ~= 'rex' then
      return system(cmd, opts, on_exit)
    end
    fake(cmd, on_exit)
  end)
end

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
  fake_rex(function(cmd, on_exit)
    calls[#calls + 1] = cmd
    on_exit(answer(label))
  end)
  t.cleanup(pane_title.release)
  return sent, calls
end

--- Show a plain panel titled `title` in place of the panel up, as each panel's toggle does
--- @param title string
local function show_in_place(title)
  terminals.hide_others(nil)
  t.panel(title)
end

--- @param list any[]
--- @param count integer
--- @param what string
local function wait_count(list, count, what)
  t.wait_for(function()
    return #list == count
  end, what)
end

--- @param title string
--- @return string
local function osc(title)
  return string.format('\27]2;%s\27\\', title)
end

t.test('an unnamed pane takes the title while a panel shows, cleared once none is up', function()
  local sent = in_rex('shell')
  local panel = t.panel('Panel')
  wait_count(sent, 1, 'the title')
  t.eq(sent[1], osc('Panel'))

  panel:hide()
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))

  panel:show()
  wait_count(sent, 3, 'the title again')
  t.eq(sent[3], osc('Panel'))
end)

t.test('a panel shown in place of another retitles the pane, asking Rex nothing more', function()
  local sent, calls = in_rex('shell')
  t.panel('First')
  wait_count(sent, 1, "the first panel's title")

  show_in_place('Second')
  wait_count(sent, 2, "the second panel's title")
  t.eq(sent[2], osc('Second'))
  t.eq(#calls, 1, 'the label reads')
end)

t.test('a panel shown in place of another before the CLI answers takes the title', function()
  local sent = in_rex('shell')
  local pending = {}
  fake_rex(function(_, on_exit)
    pending[#pending + 1] = on_exit
  end)
  t.panel('First')
  wait_count(pending, 1, 'the label read for the first panel')

  show_in_place('Second')
  wait_count(pending, 2, 'the label read for the second panel')
  pending[1](answer('shell'))
  pending[2](answer('shell'))
  wait_count(sent, 1, 'the title')
  t.settle()

  t.eq(sent, { osc('Second') })
end)

t.test('the title clears when a panel closes while unfocused', function()
  local sent = in_rex('shell')
  local code_win = vim.api.nvim_get_current_win()
  local panel = t.panel('Panel')
  wait_count(sent, 1, 'the title')

  vim.api.nvim_set_current_win(code_win)
  t.settle()
  panel:close()
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))
end)

t.test("the title clears when a panel's app exits while the code has focus", function()
  local sent = in_rex('shell')
  local code_win = vim.api.nvim_get_current_win()
  local _, exit = t.panel('Panel')
  wait_count(sent, 1, 'the title')

  vim.api.nvim_set_current_win(code_win)
  t.settle()
  exit()
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))
end)

t.test('a pane whose name was cleared counts as unnamed', function()
  local sent = in_rex('Block ' .. BLOCK:sub(-8))
  t.panel('Panel')
  wait_count(sent, 1, 'the title')
end)

t.test('a named pane keeps its title', function()
  local sent, calls = in_rex('My Pane')
  local panel = t.panel('Panel')
  wait_count(calls, 1, 'the label read')
  panel:hide()
  t.settle()

  t.eq(sent, {})
end)

t.test('a panel hidden before the CLI answers leaves the title alone', function()
  local sent = in_rex('shell')
  local pending = {}
  fake_rex(function(_, on_exit)
    pending[#pending + 1] = on_exit
  end)
  local panel = t.panel('Panel')
  wait_count(pending, 1, 'the label read')

  panel:hide()
  t.settle()
  pending[1](answer('shell'))
  t.settle()

  t.eq(sent, {})
end)

t.test('outside a Rex pane nothing is asked or sent', function()
  local sent, calls = in_rex('shell')
  t.set(vim.env, 'REX_BLOCK', nil)
  t.panel('Panel')
  t.settle()

  t.eq(calls, {})
  t.eq(sent, {})
end)

t.test("Lazygit's panel titles the pane after itself, cleared once <A-g> closes it", function()
  local sent = in_rex('shell')
  t.lazygit()
  t.press('<A-g>')
  wait_count(sent, 1, 'the title')
  t.eq(sent[1], osc('Git Changes'))

  t.press('<A-g>')
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))
end)

-- Last: claudecode.nvim stays loaded for every test after the one that loads it
t.test("the agent's panel titles the pane after itself, cleared once <A-a> hides it", function()
  local sent = in_rex('shell')
  t.claude()
  t.press('<A-a>')
  wait_count(sent, 1, 'the title')
  t.eq(sent[1], osc('Claude Code'))

  t.press('<A-a>')
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))
end)
