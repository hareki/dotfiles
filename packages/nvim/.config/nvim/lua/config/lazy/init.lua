local lazy_utils = require('config.lazy.utils')
lazy_utils.ensure_lazy()

local lg = Conf.size.float.lg
local lazy = require('lazy')
lazy.setup({
  rocks = {
    enabled = false,
  },
  ui = {
    size = { width = lg.WIDTH, height = lg.HEIGHT },
    border = 'rounded',
    backdrop = 100,
    title = ' Plugin Manager ',
    icons = {
      loaded = Conf.icons.misc.PACKAGE_ACTIVE,
      not_loaded = Conf.icons.misc.PACKAGE_INACTIVE,
    },
  },
  spec = {
    { import = 'core' },
    { import = 'core.lsp' },

    { import = 'chrome' },

    { import = 'features.navigation' },
    { import = 'features.completion' },
    { import = 'features.git' },
    { import = 'features.editing' },
    { import = 'features.search' },
    { import = 'features.diagnostics' },
    { import = 'features.formatting' },
    { import = 'features.ai' },
    { import = 'features.preview' },
  },
  defaults = {
    lazy = true,
  },
  performance = {
    rtp = {
      -- Matched against the basenames of the runtime's plugin/ files
      -- https://github.com/mrjones2014/dotfiles/blob/2a120037b2c7d7d9bf27b03088e7e91360a8f332/nvim/lua/my/plugins.lua#L14
      disabled_plugins = {
        'netrwPlugin',
        -- Neovim's directory browser, which would list the directory buffer that auto-session's
        -- no_restore_cmds unlists behind nvim-tree
        'dir',
        'gzip',
        'zip',
        'matchparen',
        'tarPlugin',
        'tutor',
        -- Remote-plugin manifest loader, inert with every provider off (config/options.lua)
        'rplugin',
        -- Its packadd extends 'runtimepath' before the first draw; init.lua adds it at VeryLazy
        'matchit',
      },
    },
  },
})
