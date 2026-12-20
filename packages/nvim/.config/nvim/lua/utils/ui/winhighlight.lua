--- A set of 'winhighlight' redirects that comes and goes on a window, beside the window's own.
--- Not a highlight namespace per window (nvim_win_set_hl_ns), which switches the window's
--- 'winhighlight' off and renders other plugins' redirects (nvim-tree's own groups) with defaults,
--- nor Snacks.util.winhl or vim.opt_local:append, which rebuild the option in `pairs` order and so
--- reorder the window's own redirects
--- @class utils.ui.winhighlight
local M = {}

--- Put `redirects` on `win`, or take them off
--- @param win integer
--- @param redirects string `from:to` pairs as 'winhighlight' takes them, comma-separated
--- @param enabled boolean
--- @return nil
function M.set(win, redirects, enabled)
  -- Setting 'winhighlight', even to its current value, redraws the whole window
  if (vim.wo[win].winhighlight:find(redirects, 1, true) ~= nil) == enabled then
    return
  end

  -- `+=` and `-=` keep the window's own redirects, like a Snacks float's (zen, a picker preview);
  -- `:set` would also write the global value, which a float opened from the window copies
  vim.api.nvim_win_call(win, function()
    vim.cmd.setlocal(string.format('winhighlight%s=%s', enabled and '+' or '-', redirects))
  end)
end

return M
