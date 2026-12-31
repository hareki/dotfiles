-- Startup code runs once, so tracing it costs more than it saves
jit.off()
-- Past its default of 1000 traces LuaJIT flushes every compiled one and starts over, which takes
-- only a second or two of editing
jit.opt.start('maxtrace=8000')
vim.api.nvim_create_autocmd('VimEnter', {
  group = vim.api.nvim_create_augroup('config.autocmds.boot-jit', { clear = true }),
  once = true,
  -- Not `callback = jit.on`, which rejects the autocmd's args table
  callback = function()
    jit.on()
  end,
})

vim.loader.enable(true)

-- A lone directory argument is the project: adopt it as the cwd before anything reads it
local first_arg = vim.fn.argv()[1]
if vim.fn.argc() == 1 and vim.fn.isdirectory(first_arg) == 1 then
  -- Not :cd, which expands `#`, `%` and `$` in the name and would abort init.lua on them
  vim.api.nvim_set_current_dir(first_arg)
end

require('config.globals')
require('config.options')
require('config.filetypes')
require('config.autocmds')

vim.api.nvim_create_autocmd('User', {
  group = vim.api.nvim_create_augroup('config.autocmds.deferred-boot', { clear = true }),
  pattern = 'VeryLazy',
  once = true,
  callback = function()
    local builtin_keymaps = require('config.builtin-keymaps')

    -- Before config.keymaps: the retitle matches Neovim's global maps by key alone
    builtin_keymaps.setup()
    require('config.keymaps')
  end,
})

require('config.lazy')
