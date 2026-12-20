-- [[ Gives lua_ls the Neovim API and the types of the plugins a Lua file requires ]]
return {
  'folke/lazydev.nvim',
  ft = 'lua',
  opts = function()
    return {
      library = {
        { path = 'snacks.nvim', words = { 'Snacks' } },
      },
    }
  end,
}
