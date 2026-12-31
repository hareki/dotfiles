local terminals = require('core.snacks-nvim.terminals')

--- The Rex pane takes the title a full-screen panel gives (terminals.win_config) while it shows,
--- unless the pane has a name of its own; with no panel up, Rex's own name for nvim comes back
--- @class core.snacks-nvim.pane-title
local M = {}

--- @class core.snacks-nvim.pane-title.State
--- @field title string? The title of the panel up as the last sync found it; a CLI answer that
--- comes late, for another one, is dropped
--- @field titled boolean Whether the pane shows a panel's title

--- @type core.snacks-nvim.pane-title.State
local state = {
  title = nil,
  titled = false,
}

--- @param title string
local function send_title(title)
  -- Through the TUI's own output, so the sequence never lands inside one the TUI is writing
  vim.api.nvim_ui_send(string.format('\27]2;%s\27\\', title))
end

--- Whether Rex named the pane: `shell` when new, `Block <id tail>` after a rename to nothing
--- @param block { block_id: string, label: string }
--- @return boolean
local function has_default_label(block)
  return block.label == 'shell' or block.label == 'Block ' .. block.block_id:sub(-8)
end

--- Clear a panel's title off the pane. Not the title from before: the shell set that one, and Rex
--- shows a name of its own over a shell's title, but not over the same text coming from nvim
--- @return nil
function M.release()
  state.title = nil
  if state.titled then
    send_title('')
    state.titled = false
  end
end

--- Title the pane after the full-screen panel that has just shown, and clear the title once none
--- is up. Does nothing outside a Rex pane
--- @return nil
function M.sync()
  local block = vim.env.REX_BLOCK
  if not block then
    return
  end

  local panel = terminals.visible()
  local title = panel and terminals.pane_title(panel)
  if title == state.title then
    return
  end
  if not title then
    M.release()
    return
  end

  state.title = title
  -- One panel straight after another: the pane took the first title for having no name of its own
  if state.titled then
    send_title(title)
    return
  end

  vim.system(
    { 'rex', 'block', 'inspect', block, '--json' },
    { text = true },
    vim.schedule_wrap(function(result)
      if title ~= state.title or result.code ~= 0 then
        return
      end

      local ok, inspected = pcall(vim.json.decode, result.stdout)
      if ok and has_default_label(inspected.block) then
        state.titled = true
        send_title(title)
      end
    end)
  )
end

return M
