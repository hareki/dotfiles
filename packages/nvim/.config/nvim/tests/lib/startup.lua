-- The startup a UI session gets, finished in a headless nvim once VimEnter has passed. Every nvim a
-- test runs in runs this file through dofile(), so a rule added here reaches them all: the boot of a
-- test file (tests/lib/boot.lua) runs the test payload after it, while an nvim a test starts runs it
-- alone, since it inherits $NVIM_TEST_PAYLOAD and a whole boot would run the test file again

--- @return integer? client_id
local function start_no_server()
  return nil
end

-- Kept off: each boot would spawn servers (typos_lsp on any buffer) that os.exit never shuts down;
-- they quit on their own once their pipe closes, within a second or two of the exit
vim.lsp.start = start_no_server

-- Headless nvim fires no UIEnter, so lazy.nvim never fires VeryLazy (config.keymaps, ...)
vim.api.nvim_exec_autocmds('User', { pattern = 'VeryLazy', modeline = false })

-- Until nvim-lspconfig's deferred enable has run (75 ms, after lazy.nvim's scheduled LazyLoad),
-- which only a loaded nvim-lspconfig has scheduled: a boot that aborted before lazy.nvim (an
-- invalid NVIM_INTEGRATION) has none coming. The cap covers a revision that never enables lua_ls
local lazy_config = package.loaded['lazy.core.config']
local lspconfig = lazy_config and lazy_config.plugins['nvim-lspconfig']
if lspconfig and lspconfig._.loaded then
  vim.wait(300, function()
    return vim.lsp.is_enabled('lua_ls')
  end, 10)
end
