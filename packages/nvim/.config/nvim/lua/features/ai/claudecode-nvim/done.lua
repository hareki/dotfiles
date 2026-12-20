local pane = require('features.ai.claudecode-nvim.pane')

--- Entry point: Claude Code's Stop hook (claude-code's `nvim-when-done.sh`) calls `mark()` through
--- `--remote-expr` on the nvim running that Claude, so this path and that name stay stable
--- @class features.ai.claudecode-nvim.done
local M = {}

--- @class features.ai.claudecode-nvim.done.State
--- @field unseen boolean The pane's Claude finished, and no look since has found the pane showing

--- @type features.ai.claudecode-nvim.done.State
local state = {
  unseen = false,
}

--- Record that the pane's Claude is done, with a notice, unless the pane shows it already
--- @param pid string The reporting Claude's
function M.mark(pid)
  if not pane.runs(pid) or pane.shows() then
    return
  end

  state.unseen = true
  UI.statusline.refresh()
  Notifier.info('The agent has finished its work', { title = 'Coding Agent' })
end

--- Whether the pane's Claude finished out of sight and the pane hasn't shown since
--- @return boolean
function M.unseen()
  return state.unseen
end

--- End the flag once the pane shows. Rex tells nvim nothing about another pane, so the look comes
--- when nvim loses the terminal's focus, as it does on the way to that pane
--- @return nil
function M.look()
  if state.unseen and pane.shows() then
    state.unseen = false
    UI.statusline.refresh()
  end
end

return M
