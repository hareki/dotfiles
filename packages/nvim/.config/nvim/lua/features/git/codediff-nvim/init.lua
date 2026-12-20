-- [[ Side-by-side diff view with VS Code's diff algorithm, a file explorer and file history ]]
return {
  UI.catppuccin(function(palette)
    return {
      CodeDiffExplorerTreeGroup = { fg = palette.yellow },
      CodeDiffHistoryTitle = { fg = palette.yellow },
    }
  end, 'codediff.nvim'),

  {
    'hareki/codediff.nvim',
    build = ':CodeDiff install',
    cmd = 'CodeDiff',
    init = function()
      -- lazy.nvim runs every `init` before it loads a plugin, so this VimLeavePre is registered
      -- ahead of auto-session's and the codediff tabs are gone before the session is saved
      vim.api.nvim_create_autocmd('VimLeavePre', {
        group = vim.api.nvim_create_augroup('features.git.codediff-nvim.close-tabs-on-exit', {
          clear = true,
        }),
        callback = function()
          local codediff_utils = require('features.git.codediff-nvim.utils')
          codediff_utils.close_tabs()
        end,
      })
    end,

    keys = {
      {
        '<leader>g',
        '<cmd>CodeDiff<cr>',
        desc = 'CodeDiff: Open',
      },
    },

    opts = function()
      return {
        diff = {
          navigation_message = false,
        },
        keymaps = {
          view = {
            next_hunk = ']h',
            prev_hunk = '[h',
          },
        },
        explorer = {
          indent_markers = false,
          auto_open_on_cursor = true,
          position = 'right',
          width = UI.layout.side_panel_width('sm'),
          view_mode = 'tree',

          icons = {
            folder_closed = Conf.icons.file_tree.FOLDER,
            folder_open = Conf.icons.file_tree.FOLDER_OPEN,
          },
        },
      }
    end,

    config = function(_, opts)
      local codediff_utils = require('features.git.codediff-nvim.utils')
      local group =
        vim.api.nvim_create_augroup('features.git.codediff-nvim.restore-focus', { clear = true })

      vim.api.nvim_create_autocmd('User', {
        group = group,
        pattern = 'CodeDiffFileSelect',
        callback = codediff_utils.remember_selection,
      })

      -- The diff tab's windows are destroyed (tabclose) before CodeDiffClose fires, and all but the
      -- current one before TabLeave, so snapshot the modified pane's scroll/cursor ahead of that
      vim.api.nvim_create_autocmd('TabClosedPre', {
        group = group,
        callback = codediff_utils.capture_view,
      })

      -- On close, show the last-focused file in the initial tab at its scroll position
      vim.api.nvim_create_autocmd('User', {
        group = group,
        pattern = 'CodeDiffClose',
        callback = codediff_utils.restore_focus,
      })

      local codediff = require('codediff')
      codediff.setup(opts)
    end,
  },
}
