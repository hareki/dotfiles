local panel = require('features.ai.claudecode-nvim.panel')

--- The Rex pane's title while the agent panel shows, unless the pane has a name of its own. Hidden,
--- the panel clears the title, and the pane goes back to the name Rex makes up for nvim
--- @class features.ai.claudecode-nvim.pane-title
local M = {}

local TITLE = 'Claude Code'

--- @class features.ai.claudecode-nvim.pane-title.State
--- @field visible boolean The panel's visibility as the last sync found it
--- @field titled boolean Whether the pane shows the panel's title
--- @field sync_id integer Counts the syncs, so a CLI answer that comes after a newer one is dropped

--- @type features.ai.claudecode-nvim.pane-title.State
local state = {
  visible = false,
  titled = false,
  sync_id = 0,
}

--- @param title string
local function send_title(title)
  -- Through the TUI's own output, so the sequence never lands inside one the TUI is writing
  vim.api.nvim_ui_send(string.format('\27]2;%s\27\\', title))
end

--- Whether the pane's label is one Rex gave it: `shell` for a new pane, `Block <id tail>` once a
--- rename to nothing has cleared a name
--- @param block { block_id: string, label: string }
--- @return boolean
local function has_default_label(block)
  return block.label == 'shell' or block.label == 'Block ' .. block.block_id:sub(-8)
end

--- Clear the panel's title off the pane. Not the title from before: the shell set that one, and Rex
--- shows a name of its own over a shell's title, but not over the same text coming from nvim
--- @return nil
function M.release()
  state.visible = false
  state.sync_id = state.sync_id + 1
  if state.titled then
    send_title('')
    state.titled = false
  end
end

--- Title the pane after the panel when it has just shown, and clear the title when it has just
--- hidden. Does nothing outside a Rex pane
--- @return nil
function M.sync()
  local block = vim.env.REX_BLOCK
  if not block then
    return
  end

  local visible = panel.visible()
  if visible == state.visible then
    return
  end
  if not visible then
    M.release()
    return
  end

  state.visible = true
  state.sync_id = state.sync_id + 1
  local sync_id = state.sync_id
  vim.system(
    { 'rex', 'block', 'inspect', block, '--json' },
    { text = true },
    vim.schedule_wrap(function(result)
      if sync_id ~= state.sync_id or result.code ~= 0 then
        return
      end

      local ok, inspected = pcall(vim.json.decode, result.stdout)
      if ok and has_default_label(inspected.block) then
        state.titled = true
        send_title(TITLE)
      end
    end)
  )
end

return M
