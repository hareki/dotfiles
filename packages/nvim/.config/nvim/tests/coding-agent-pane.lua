-- features.ai.claudecode-nvim's <A-a>, on a stand-in Claude in a Rex server of the test's own: the
-- pane it starts the agent in beside nvim's, zoomed in turn with nvim's, and what the config asks
-- Rex about that pane

local t = require('tests.lib.helpers')
local pane = require('features.ai.claudecode-nvim.pane')

--- The tab holding nvim's block, as Rex describes it
--- @param agent tests.lib.helpers.Agent
--- @return table window
local function tab(agent)
  return agent.rex({ 'api', 'call', '-s', agent.editor, 'session.view', '{}' }).windows[1]
end

t.test('<A-a> starts the agent in a pane beside nvim, zoomed and in focus', function()
  local agent = t.claude()
  t.eq(pane.block(), nil, 'no pane before the press')

  t.press('<A-a>')
  local start = agent.started(1)
  t.eq(start.args, {}, 'the arguments')
  -- The pane starts from Rex's environment, and Claude's hooks reach nvim through this
  t.eq(start.nvim, vim.v.servername, "the pane's $NVIM")

  local block = t.ok(pane.block(), 'no pane after the press')
  local window = tab(agent)
  local split = t.ok(window.layers[1].layout.split, "nvim's block is not split")
  t.eq({ split.before.block_id, split.after.block_id }, { agent.editor, block }, 'the panes')
  t.eq(split.ratio, 0.5, 'the split names no ratio, which Autobalance would override')
  t.eq(window.zoomed_block_id, block, 'the zoomed pane')
  t.eq(window.focused_block_id, block, 'the pane in focus')
  -- A label of its own would take the place of Claude's title in the pane's name
  t.eq(window.layers[1].blocks[2].label, window.layers[1].blocks[1].label, "the pane's label")
end)

t.test('<A-a> zooms the running pane again, from the zoom of nvim and from the split', function()
  local agent = t.claude()
  t.press('<A-a>')
  agent.started(1)
  local block = pane.block()

  agent.leave()
  t.eq(tab(agent).zoomed_block_id, agent.editor, "nvim's pane zoomed before the press")
  t.press('<A-a>')
  t.eq(tab(agent).zoomed_block_id, block, 'the zoomed pane after the press')

  local unzoom = vim.json.encode({ block_id = block, zoom = false })
  agent.rex({ 'api', 'call', '-s', agent.editor, 'session.zoom_block', unzoom })
  agent.rex({ 'focus', '-s', agent.editor, agent.editor })
  t.press('<A-a>')
  local window = tab(agent)
  t.eq(window.zoomed_block_id, block, 'the zoomed pane after the press from the split')
  t.eq(pane.block(), block, 'the same pane')
  t.eq(#window.layers[1].blocks, 2, 'the panes of the tab')
end)

t.test('the pane shows until another pane is zoomed over it', function()
  local agent = t.claude()
  t.eq(pane.shows(), false, 'no pane yet')

  t.press('<A-a>')
  agent.started(1)
  t.eq(pane.shows(), true, 'zoomed')

  agent.leave()
  t.eq(pane.shows(), false, "under nvim's zoom")

  local unzoom = vim.json.encode({ block_id = agent.editor, zoom = false })
  agent.rex({ 'api', 'call', '-s', agent.editor, 'session.zoom_block', unzoom })
  t.eq(pane.shows(), true, 'beside nvim, neither zoomed')

  local detach = vim.json.encode({ block_id = pane.block() })
  agent.rex({ 'api', 'call', '-s', agent.editor, 'session.detach_block', detach })
  t.eq(pane.shows(), false, 'taken out of the layout')
end)

t.test("only the pane's own Claude counts as the one it runs", function()
  local agent = t.claude()
  t.eq(pane.runs(tostring(vim.uv.os_getpid())), false, 'no pane yet')

  t.press('<A-a>')
  local pid = agent.started(1).pid
  t.eq(pane.runs(pid), true, "the pane's own")
  -- One the pane's Claude ran itself, or one in a terminal of nvim's
  t.eq(pane.runs(tostring(tonumber(pid) + 1)), false, 'a Claude with another pid')
  -- A hook's expression as tests/entry-points.lua evaluates it, its variable unexpanded
  t.eq(pane.runs('$CLAUDE_PID'), false, 'no pid')
end)

t.test('a pane that closed by itself no longer runs, and <A-a> starts another', function()
  local agent = t.claude()
  t.press('<A-a>')
  local first = agent.started(1).pid
  t.eq(pane.running(), true, 'the pane runs')

  agent.quit()
  t.eq(pane.running(), false, 'the pane after its Claude quit')
  t.eq(pane.runs(first), false, 'the Claude that quit')

  t.press('<A-a>')
  t.ok(pane.runs(agent.started(2).pid), 'the pane runs another Claude')
end)
