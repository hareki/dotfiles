-- features.ai.claudecode-nvim.done: the pane's agent finishing out of sight is notified and shows
-- in the statusline until nvim, losing the terminal's focus, finds the pane showing; no other
-- Claude's finish does

local t = require('tests.lib.helpers')
local done = require('features.ai.claudecode-nvim.done')

--- Start the agent pane through <A-a>, on a stand-in Claude that runs until the test ends
--- @return tests.lib.helpers.Agent agent
--- @return string pid Its Claude's, as that Claude's hooks report it
local function open_pane()
  local agent = t.claude()
  t.press('<A-a>')
  return agent, agent.started(1).pid
end

--- nvim losing the terminal's focus, as Rex reports it once another pane has it
local function lose_focus()
  vim.api.nvim_exec_autocmds('FocusLost', {})
end

--- A Claude finishing, as its Stop hook reports it. The flag is the module's own, so when the
--- test ends the pane, under nvim's zoom then, shows to clear whatever it left
--- @param pid string The Claude's
--- @return { level: integer, title?: string, msg: string }[] notices What the finish notified
local function finish(pid)
  t.cleanup(function()
    if done.unseen() then
      t.press('<A-a>')
      lose_focus()
      t.eq(done.unseen(), false, 'a shown pane clears the flag the test left')
    end
  end)
  local notices = t.notices()
  done.mark(pid)
  return notices
end

--- Wait for the statusline lualine last rendered to show the agent's icon, or to drop it
--- @param shown boolean
--- @param msg string
local function await_icon(shown, msg)
  local icon = vim.trim(Conf.icons.cmp_kinds.CodingAgent)
  t.wait_for(function()
    local text = vim.api.nvim_eval_statusline(vim.o.statusline, {}).str
    return (text:find(icon, 1, true) ~= nil) == shown
  end, msg)
end

t.test(
  "a finish under nvim's zoom shows in the statusline until nvim leaves for the pane",
  function()
    local agent, pid = open_pane()
    agent.leave()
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
    lose_focus()
    await_icon(false, 'the icon to go once the pane shows')
    t.eq(done.unseen(), false, 'unseen after nvim left for the pane')
  end
)

t.test('a finish in a pane that shows is not flagged', function()
  local _, pid = open_pane()
  local notices = finish(pid)
  t.eq(done.unseen(), false)
  t.eq(#notices, 0, 'no notice')
end)

t.test('a flagged finish stays until the pane shows', function()
  local agent, pid = open_pane()
  agent.leave()

  local notices = finish(pid)
  t.eq(done.unseen(), true, 'unseen after the finish')
  t.eq(#notices, 1, 'a notice')

  -- Focus on another app, or on a pane that is not the agent's
  lose_focus()
  t.eq(done.unseen(), true, "unseen after losing focus with the pane still under nvim's zoom")

  t.press('<A-a>')
  lose_focus()
  t.eq(done.unseen(), false, 'unseen with the pane showing')

  -- Seen once: back in nvim, nothing returns
  agent.leave()
  lose_focus()
  t.eq(done.unseen(), false, 'unseen back in nvim')
end)

t.test('losing focus asks Rex nothing while no finish is flagged', function()
  open_pane()
  local asked = t.spy(vim, 'system')
  lose_focus()
  t.eq(#asked, 0)
end)

t.test("the finish of a Claude that is not the pane's is neither flagged nor notified", function()
  local agent = t.claude()
  local notices = t.notices()
  done.mark(tostring(vim.uv.os_getpid()))
  t.eq(done.unseen(), false, 'no pane yet')

  t.press('<A-a>')
  local pid = agent.started(1).pid
  agent.leave()
  -- One in a terminal of nvim's, or one the pane's Claude ran itself
  done.mark(tostring(tonumber(pid) + 1))
  t.eq(done.unseen(), false, 'a Claude with another pid')

  -- The hook's expression as tests/entry-points.lua evaluates it, its variable unexpanded
  done.mark('$CLAUDE_PID')
  t.eq(done.unseen(), false, 'no pid')
  t.eq(#notices, 0, 'no notice')
end)
