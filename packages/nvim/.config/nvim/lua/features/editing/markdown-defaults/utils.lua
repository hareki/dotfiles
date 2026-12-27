--- @class features.editing.markdown-defaults.utils
local M = {}

-- Holds each buffer's wait for a real window
local wrap_group = vim.api.nvim_create_augroup(
  'features.editing.markdown-defaults.wrap-in-real-window',
  { clear = true }
)

--- @return true? done Also deletes the BufWinEnter autocmd apply() adds
local function wrap_in_real_window()
  if vim.fn.win_gettype() ~= 'autocmd' then
    -- Local only: vim.wo also sets the global value that later buffers and splits inherit
    vim.wo[0][0].wrap = true
    return true
  end
end

--- Wrap a markdown buffer's lines; runs on its FileType
--- @param buf integer
--- @return nil
function M.apply(buf)
  if wrap_in_real_window() then
    return
  end

  -- A hidden bufload() fires FileType and BufWinEnter in the autocmd window: wait for a real one
  vim.api.nvim_clear_autocmds({ group = wrap_group, buf = buf })
  vim.api.nvim_create_autocmd('BufWinEnter', {
    group = wrap_group,
    buf = buf,
    callback = wrap_in_real_window,
  })
end

return M
