--- The tool this nvim is the editor of, named where the repo name sits standalone, so the
--- statusline requires it in integration mode only
--- @class chrome.lualine-nvim.components.host
local M = {}

local host = assert(UI.integration.host, 'nvim runs standalone')

--- @return string label
function M.get()
  return host.label
end

M.icon = host.icon
M.color = host.color

return M
