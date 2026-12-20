-- [[ Lazygit in a full-screen panel, and the git branches picker ]]

--- @module 'features.git.snacks-nvim.lazygit'
local lazygit = Defer.on_exported_call('features.git.snacks-nvim.lazygit')

--- @module 'snacks.picker'
local picker = Defer.on_exported_call('snacks.picker')

return {
  UI.which_key({
    specs = { '<leader>fg', group = 'Git: Find' },
    rules = { pattern = 'lazygit', icon = Conf.icons.git.GIT, color = Conf.icons.colors.GIT },
  }),

  {
    'snacks.nvim',
    -- Startup hook: lazy.nvim runs `init` for one fragment only (see docs/conventions/split-plugins.md)
    opts = lazygit.track_last_focus,
  },

  {
    'snacks.nvim',
    keys = {
      { '<leader>fgb', picker.git_branches, desc = 'Find Git Branches' },
      {
        '<A-g>',
        lazygit.toggle,
        mode = { 'n', 'x', 't', 'i' },
        desc = 'Toggle Lazygit',
      },
    },

    opts = {
      lazygit = { enabled = true, configure = false },
    },
  },
}
