-- cmd+a goes from nvim to its Claude Code pane and back. nvim starts that pane beside its own
-- and zooms it (claudecode.nvim's rex provider); the same key in that pane zooms nvim's again

local TERMINAL = 'com.superlogical.terminal'
local AGENT = 'claude'
local EDITOR = 'nvim'

--- A layout node: a pane, or a split holding two nodes
--- @alias Layout { block_id?: string, split?: { before: Layout, after: Layout } }

--- The first pane under `node` with nvim in the foreground
--- @param node Layout
--- @return string? block_id
local function editor_under(node)
  if node.split then
    return editor_under(node.split.before) or editor_under(node.split.after)
  end

  local process = rex.block.call(TERMINAL, 'process', { block_id = node.block_id })
  local foreground = process and process.foreground
  return foreground and foreground.name == EDITOR and node.block_id or nil
end

--- The nvim pane nearest to `block_id` under `node`: nvim splits its own pane for the agent, so
--- that is the first one across the innermost split around the agent's pane that has any
--- @param node Layout
--- @param block_id string
--- @return boolean found Whether `block_id` is under `node`
--- @return string? editor
local function editor_beside(node, block_id)
  if not node.split then
    return node.block_id == block_id
  end

  local sides = { node.split.before, node.split.after }
  for index, side in ipairs(sides) do
    local found, editor = editor_beside(side, block_id)
    if found then
      return true, editor or editor_under(sides[3 - index])
    end
  end
  return false
end

--- The nvim pane that started the agent in `block_id`, as far as the layout tells
--- @param block_id string
--- @return string? editor
local function editor_of(block_id)
  local view = rex.session.view({})
  for _, window in ipairs(view and view.windows or {}) do
    for _, layer in ipairs(window.layers) do
      local found, editor = editor_beside(layer.layout, block_id)
      if found then
        return editor
      end
    end
  end
end

rex.action({
  name = 'toggle_coding_agent',
  title = 'Go to the Coding Agent, or Back to Its Editor',
  description = "In the Claude Code pane nvim started, zoom nvim's pane. Elsewhere, send alt+a, which nvim reads as the way to that pane.",
  run = function(ctx)
    local process = rex.block.call(TERMINAL, 'process', {})
    local child = process and process.child
    -- claudecode.nvim starts Claude as the pane's own program. One typed at a prompt has its shell
    -- there, and belongs to no nvim
    local editor = child and child.name == AGENT and editor_of(ctx.block_id)
    if not editor then
      rex.block.call(TERMINAL, 'write', { data = '\27a' }) -- nvim: <A-a>, coding agent pane
      return
    end

    -- Focuses the pane too. A focus of its own would end the agent's zoom first and show the split
    local _, err = rex.session.zoom_block({ block_id = editor, zoom = true })
    if err ~= nil then
      error(err, 0)
    end
  end,
})

rex.bind('cmd+a', 'toggle_coding_agent')
