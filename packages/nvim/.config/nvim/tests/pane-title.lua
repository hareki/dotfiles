-- core.snacks-nvim.pane-title: the Rex pane takes the title of the full-screen panel up (the
-- agent's, Lazygit's), and Rex's own name for it back once none is, unless the pane has a name of
-- its own

local t = require('tests.lib.helpers')
local pane_title = require('core.snacks-nvim.pane-title')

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

--- Open the agent panel through <A-a>, on a stand-in Claude that runs until the test ends
--- @return fun() quit Quit its Claude (see t.claude())
local function open_panel()
  local _, quit = t.claude()
  t.press('<A-a>')
  return quit
end

--- Put a stand-in lazygit first on the PATH, running until the test ends, when its panel closes
local function stand_in_lazygit()
  local bin = vim.fs.joinpath(vim.uv.cwd(), 'lazygit-bin')
  vim.fn.mkdir(bin, 'p')
  vim.fn.writefile({ '#!/bin/sh', 'exec sleep 1000' }, vim.fs.joinpath(bin, 'lazygit'))
  vim.fn.setfperm(vim.fs.joinpath(bin, 'lazygit'), 'rwxr-xr-x')

  t.set(vim.env, 'PATH', bin .. ':' .. vim.env.PATH)
  t.cleanup(function()
    for _, terminal in ipairs(Snacks.terminal.list()) do
      if vim.b[terminal.buf].snacks_terminal.cmd[1] == 'lazygit' then
        terminal:close()
      end
    end
  end)
end

--- Press <A-g>, in Terminal mode as a panel would be, or Normal mode from the code
local function toggle_lazygit()
  t.map_callback(vim.bo.buftype == 'terminal' and 't' or 'n', '<A-g>')()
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

t.test('an unnamed pane takes the title while the panel shows, cleared once it hides', function()
  local sent = in_rex('shell')
  open_panel()
  wait_count(sent, 1, 'the title')
  t.eq(sent[1], osc('Claude Code'))

  t.press('<A-a>')
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))

  t.press('<A-a>')
  wait_count(sent, 3, 'the title again')
  t.eq(sent[3], osc('Claude Code'))
end)

t.test("Lazygit's panel titles the pane after itself", function()
  local sent = in_rex('shell')
  stand_in_lazygit()
  toggle_lazygit()
  wait_count(sent, 1, 'the title')
  t.eq(sent[1], osc('Git Changes'))

  toggle_lazygit()
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))
end)

t.test('a panel shown in place of another retitles the pane, asking Rex nothing more', function()
  local sent, calls = in_rex('shell')
  stand_in_lazygit()
  open_panel()
  wait_count(sent, 1, "the agent's title")

  toggle_lazygit()
  wait_count(sent, 2, "Lazygit's title")
  t.eq(sent[2], osc('Git Changes'))
  t.eq(#calls, 1, 'the label reads')
end)

t.test('a panel shown in place of another before the CLI answers takes the title', function()
  local sent = in_rex('shell')
  local pending = {}
  fake_rex(function(_, on_exit)
    pending[#pending + 1] = on_exit
  end)
  stand_in_lazygit()
  open_panel()
  wait_count(pending, 1, "the label read for the agent's panel")

  toggle_lazygit()
  wait_count(pending, 2, "the label read for Lazygit's panel")
  pending[1](answer('shell'))
  pending[2](answer('shell'))
  wait_count(sent, 1, 'the title')
  t.settle()

  t.eq(sent, { osc('Git Changes') })
end)

t.test('the title clears when the panel closes while unfocused', function()
  local sent = in_rex('shell')
  local code_win = vim.api.nvim_get_current_win()
  local quit = open_panel()
  wait_count(sent, 1, 'the title')

  vim.api.nvim_set_current_win(code_win)
  t.settle()
  quit()
  wait_count(sent, 2, 'the title cleared')
  t.eq(sent[2], osc(''))
end)

t.test('a pane whose name was cleared counts as unnamed', function()
  local sent = in_rex('Block ' .. BLOCK:sub(-8))
  open_panel()
  wait_count(sent, 1, 'the title')
end)

t.test('a named pane keeps its title', function()
  local sent, calls = in_rex('My Pane')
  open_panel()
  wait_count(calls, 1, 'the label read')
  t.press('<A-a>')
  t.settle()

  t.eq(sent, {})
end)

t.test('a panel hidden before the CLI answers leaves the title alone', function()
  local sent = in_rex('shell')
  local pending = {}
  fake_rex(function(_, on_exit)
    pending[#pending + 1] = on_exit
  end)
  open_panel()
  wait_count(pending, 1, 'the label read')

  t.press('<A-a>')
  t.settle()
  pending[1](answer('shell'))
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
