-- features.ai.claudecode-nvim.session: the agent pane's Claude session travels in the nvim session,
-- and a pane's first start after a restore resumes it; tests/entry-points.lua runs the hook itself

local t = require('tests.lib.helpers')
local auto_session = require('auto-session')
local auto_session_config = require('auto-session.config')
local pane = require('features.ai.claudecode-nvim.pane')
local session = require('features.ai.claudecode-nvim.session')

local ID = '2f713e74-6c61-4eb1-9a81-8b3fa75cc447'
-- The arguments of a Claude that resumes the session
local RESUME = { '--resume', ID }

-- The module's state is its own: every test starts and ends with none
local function reset()
  session.forget()
  t.cleanup(session.forget)
end

--- A conversation file, as Claude leaves one once a session got a prompt
--- @return string path
local function transcript()
  return t.write('claude-projects/' .. ID .. '.jsonl', { '{}' })
end

--- What the next nvim gets back: the saved data, handed over as a restore does
--- @param data string?
local function restore(data)
  session.forget()
  if data then
    session.restore('a session', data)
  end
end

--- Point auto-session at session files of the test's own, not the user's
local function private_sessions()
  local dir = vim.fs.joinpath(vim.uv.cwd(), 'nvim-sessions')
  t.set(auto_session_config, 'root_dir', dir .. '/')
  t.set(auto_session_config.session_lens.session_control, 'control_dir', dir .. '/control/')
end

t.test('auto-session saves the session with the nvim session and restores it', function()
  reset()
  private_sessions()

  local agent = t.claude()
  t.press('<A-a>')
  session.report(ID, transcript(), agent.started(1).pid)
  t.ok(auto_session.save_session('with a Claude session'), 'saved')
  session.forget()
  t.ok(auto_session.save_session('without one'), 'saved')

  t.ok(auto_session.restore_session('with a Claude session'), 'restored')
  t.eq(vim.json.decode(t.ok(session.save())).id, ID, 'the session came back')

  t.ok(auto_session.restore_session('without one'), 'restored')
  t.eq(session.save(), nil, 'the restore left none of the session before it')

  t.ok(auto_session.restore_session('with a Claude session'), 'restored')
  t.press('<A-a>')
  t.eq(agent.started(2).args, RESUME, 'the restore closed the pane, and its next start resumes')
end)

t.test('a restore closes the running pane without reporting its Claude as failed', function()
  reset()
  private_sessions()
  t.ok(auto_session.save_session('another'), 'saved')
  local agent = t.claude()
  t.press('<A-a>')
  agent.started(1)
  local notices = t.notices()

  -- As the session picker restores
  t.ok(auto_session.autosave_and_restore('another'), 'restored')
  t.eq(pane.block(), nil, 'the pane is gone')
  -- claudecode.nvim schedules its notices
  t.settle()
  local errors = vim.tbl_filter(function(notice)
    return notice.level == vim.log.levels.ERROR
  end, notices)
  t.eq(errors, {})
end)

t.test('only the Claude of the pane is recorded', function()
  reset()
  session.report(ID, transcript(), tostring(vim.uv.os_getpid()))
  t.eq(session.save(), nil, 'no pane yet')

  local agent = t.claude()
  t.press('<A-a>')
  local pid = agent.started(1).pid
  session.report(ID, transcript(), tostring(tonumber(pid) + 1))
  t.eq(session.save(), nil, 'a Claude with another pid')

  -- The hook's expression as tests/entry-points.lua evaluates it, its variables unexpanded
  session.report('$session_id', '$transcript', '$CLAUDE_PID')
  t.eq(session.save(), nil, 'no pid')

  session.report(ID, transcript(), pid)
  t.eq(vim.json.decode(t.ok(session.save())).id, ID, "the pane's own")
end)

t.test('a restored session is resumed by the first start only', function()
  reset()
  local agent = t.claude()
  t.press('<A-a>')
  session.report(ID, transcript(), agent.started(1).pid)
  agent.quit()
  t.press('<A-a>')
  t.eq(agent.started(2).args, {}, 'a session of this nvim is not one to resume')
  agent.quit()

  restore(session.save())
  t.press('<A-a>')
  t.eq(agent.started(3).args, RESUME, 'the first start')
  agent.quit()
  t.press('<A-a>')
  t.eq(agent.started(4).args, {}, 'a start after it is fresh')
  t.eq(vim.json.decode(t.ok(session.save())).id, ID, 'saved again before Claude has reported')
end)

t.test('a press with the pane running leaves the restored session to the next start', function()
  reset()
  local agent = t.claude()
  t.press('<A-a>')
  agent.started(1)
  restore(vim.json.encode({ id = ID, transcript = transcript() }))

  -- claudecode.nvim asks for its command on every press
  t.press('<A-a>')
  t.press('<A-a>')
  agent.quit()
  t.press('<A-a>')
  t.eq(agent.started(2).args, RESUME, 'the next start')
end)

t.test('a restored session no pane took is saved again', function()
  reset()
  local agent = t.claude()
  t.press('<A-a>')
  session.report(ID, transcript(), agent.started(1).pid)
  local data = session.save()

  restore(data)
  t.eq(vim.json.decode(t.ok(session.save())).id, ID)
end)

t.test('a /clear moves the pane to the session Claude reports next', function()
  reset()
  local other = '11111111-2222-3333-4444-555555555555'
  restore(vim.json.encode({ id = ID, transcript = transcript() }))

  local agent = t.claude()
  t.press('<A-a>')
  local start = agent.started(1)
  t.eq(start.args, RESUME)
  session.report(other, transcript(), start.pid)
  t.eq(vim.json.decode(t.ok(session.save())).id, other)
end)

t.test('a session that never got a prompt is not resumed', function()
  reset()
  local missing = vim.fs.joinpath(vim.uv.cwd(), 'claude-projects', 'never-written.jsonl')
  restore(vim.json.encode({ id = ID, transcript = missing }))

  local agent = t.claude()
  t.press('<A-a>')
  t.eq(agent.started(1).args, {}, 'Claude has no conversation to resume')
  t.eq(session.save(), nil, 'and it is dropped')
end)

t.test('an nvim session without a Claude session leaves none of the one before', function()
  reset()
  local agent = t.claude()
  t.press('<A-a>')
  session.report(ID, transcript(), agent.started(1).pid)

  restore(nil)
  agent.quit()
  t.eq(session.save(), nil)
  t.press('<A-a>')
  t.eq(agent.started(2).args, {})
end)
