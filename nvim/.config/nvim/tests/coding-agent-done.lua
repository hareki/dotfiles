-- features.ai.claudecode-nvim.done: the panel's agent finishing out of sight is notified and shows
-- in the statusline until the statusline finds the panel showing; no other Claude's finish does

local t = require('tests.lib.helpers')
local done = require('features.ai.claudecode-nvim.done')

--- Open the agent panel through <A-a>, on a stand-in Claude that runs until the test ends
--- @return string pid Its Claude's, as that Claude's hooks report it
local function open_panel()
  local started = t.claude()
  t.press('<A-a>')
  return started(1).pid
end

--- A Claude finishing, as its Stop hook reports it. The flag is the module's own, so when the
--- test ends the panel, hidden then, shows to clear whatever it left
--- @param pid string The Claude's
--- @return { level: integer, title?: string, msg: string }[] notices What the finish notified
local function finish(pid)
  t.cleanup(function()
    if done.unseen() then
      t.press('<A-a>')
      t.eq(done.unseen(), false, 'a shown panel clears the flag the test left')
    end
  end)
  local notices = t.notices()
  done.mark(pid)
  return notices
end

--- Wait for the statusline lualine last rendered to show the agent's icon, or to drop it. Asked
--- from a code window: lualine has drawn none yet for a float just entered
--- @param shown boolean
--- @param msg string
local function await_icon(shown, msg)
  local icon = vim.trim(Conf.icons.cmp_kinds.CodingAgent)
  t.wait_for(function()
    local text = vim.api.nvim_eval_statusline(vim.o.statusline, {}).str
    return (text:find(icon, 1, true) ~= nil) == shown
  end, msg)
end

t.test('a finish under a hidden panel shows in the statusline until it finds the panel', function()
  local code_win = vim.api.nvim_get_current_win()
  local pid = open_panel()
  t.press('<A-a>')
  await_icon(false, 'a statusline without the icon before the finish')

  local notices = finish(pid)
  t.eq(done.unseen(), true, 'unseen after the finish')
  t.eq(notices, {
    {
      level = vim.log.levels.INFO,
      title = 'Coding Agent',
      msg = 'The agent has finished its work',
    },
  })
  await_icon(true, 'the icon after the finish')

  t.press('<A-a>')
  vim.api.nvim_set_current_win(code_win)
  await_icon(false, 'the icon to go once the panel shows')
  t.eq(done.unseen(), false, 'unseen after the statusline found the panel')
end)

t.test('a finish under a visible panel is not flagged', function()
  local notices = finish(open_panel())
  t.eq(done.unseen(), false)
  t.eq(#notices, 0, 'no notice')
end)

t.test('a finish under a hidden panel is flagged until the panel shows again', function()
  local pid = open_panel()
  t.press('<A-a>')

  local notices = finish(pid)
  t.eq(done.unseen(), true, 'unseen after the finish')
  t.eq(#notices, 1, 'a notice')

  -- Focus moving between other windows leaves it
  vim.cmd.split()
  t.eq(done.unseen(), true, 'unseen after entering another window')
  vim.cmd.close()

  t.press('<A-a>')
  t.eq(done.unseen(), false, 'unseen with the panel showing again')

  -- Seen once: hiding the panel again brings nothing back
  t.press('<A-a>')
  t.eq(done.unseen(), false, 'unseen after hiding the panel again')
end)

t.test('a panel in another tab does not count as showing', function()
  local pid = open_panel()
  t.tab()

  local notices = finish(pid)
  t.eq(done.unseen(), true, 'unseen after the finish')
  t.eq(#notices, 1, 'a notice')

  vim.cmd.tabclose()
  t.eq(done.unseen(), false, 'unseen back in the tab of the panel')
end)

t.test("the finish of a Claude that is not the panel's is neither flagged nor notified", function()
  local notices = t.notices()
  done.mark(tostring(vim.uv.os_getpid()))
  t.eq(done.unseen(), false, 'no panel yet')

  local pid = open_panel()
  t.press('<A-a>')
  -- One in another terminal, or one the panel's Claude ran itself
  done.mark(tostring(tonumber(pid) + 1))
  t.eq(done.unseen(), false, 'a Claude with another pid')

  -- The hook's expression as tests/entry-points.lua evaluates it, its variable unexpanded
  done.mark('$CLAUDE_PID')
  t.eq(done.unseen(), false, 'no pid')
  t.eq(#notices, 0, 'no notice')
end)
