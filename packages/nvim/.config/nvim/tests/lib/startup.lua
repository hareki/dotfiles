-- The startup a UI session gets, finished headless after VimEnter, by every nvim a test runs in: a
-- child nvim runs it alone, as a whole boot would run the $NVIM_TEST_PAYLOAD it inherits again

--- @return integer? client_id
local function start_no_server()
  return nil
end

-- Kept off: each boot would spawn servers (typos_lsp on any buffer) that os.exit never shuts down;
-- they quit on their own once their pipe closes, within a second or two of the exit
vim.lsp.start = start_no_server

-- Headless nvim fires no UIEnter, so lazy.nvim never fires VeryLazy (config.keymaps, ...)
vim.api.nvim_exec_autocmds('User', { pattern = 'VeryLazy', modeline = false })

-- Until nvim-lspconfig's deferred enable has run (75 ms, after lazy.nvim's scheduled LazyLoad);
-- the cap covers a revision that never enables lua_ls
vim.wait(300, function()
  return vim.lsp.is_enabled('lua_ls')
end, 10)
