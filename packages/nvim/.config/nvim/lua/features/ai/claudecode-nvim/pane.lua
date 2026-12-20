--- The agent pane: the Rex pane claudecode.nvim's rex provider runs Claude in, beside nvim's own.
--- What Rex knows about it (whether it shows, which Claude is its own) is asked on the spot,
--- about 20 ms a question
--- @class features.ai.claudecode-nvim.pane
local M = {}

local TIMEOUT_MS = 2000

--- Ask Rex, without letting it start a server: a missing one is not the one nvim runs in
--- @param args string[]
--- @return table? answer Its JSON, nil when Rex has none
local function rex(args)
  local command = vim.list_extend({ 'rex', '--autostart=false' }, args)
  -- Raises without a `rex` to run
  local ok, result = pcall(function()
    return vim.system(command, { text = true }):wait(TIMEOUT_MS)
  end)
  if not ok or result.code ~= 0 then
    return nil
  end

  local decoded, answer = pcall(vim.json.decode, result.stdout, { luanil = { object = true } })
  return decoded and answer or nil
end

--- The pane's block, once claudecode.nvim has started one. It learns that a pane closed by itself
--- only when it next looks, so until then that pane still counts
--- @return string? block
function M.block()
  -- Without the plugin loaded there is no pane, and asking must not load it
  local terminal = package.loaded['claudecode.terminal']
  return terminal and terminal.get_active_pane()
end

--- Whether the pane is still there
--- @return boolean
function M.running()
  local block = M.block()
  return block ~= nil and rex({ 'block', 'call', '-b', block, 'process' }) ~= nil
end

--- Whether the pane is what its tab shows: in the layout, with no other pane zoomed over it
--- @return boolean
function M.shows()
  local block = M.block()
  -- A block stands for its session
  local view = block and rex({ 'api', 'call', '-s', block, 'session.view', '{}' })
  for _, window in ipairs(view and view.windows or {}) do
    for _, layer in ipairs(window.layers) do
      for _, placed in ipairs(layer.blocks) do
        if placed.block_id == block then
          return window.zoomed_block_id == nil or window.zoomed_block_id == block
        end
      end
    end
  end
  return false
end

--- Whether the Claude of `pid` is the pane's own program: claudecode.nvim starts it without a shell
--- Every Claude with this nvim's $NVIM reports here, one the pane's own ran and one in a terminal
--- of nvim's among them
--- @param pid string As a hook passes its `$CLAUDE_PID`
--- @return boolean
function M.runs(pid)
  local block = M.block()
  local process = block and rex({ 'block', 'call', '-b', block, 'process' })
  local child = process and process.child
  return child ~= nil and child.pid == tonumber(pid)
end

return M
