-- [[ Popup of the line's diagnostics, opened on every diagnostic jump ]]

--- @module 'utils.popup'
local popup = Defer.on_exported_call('utils.popup')

return {
  'hareki/eagle.nvim',
  cmd = { 'EagleWin', 'EagleWinLineDiagnostic' },

  init = function()
    -- On VeryLazy: vim.diagnostic stays off the startup path
    vim.api.nvim_create_autocmd('User', {
      group = vim.api.nvim_create_augroup(
        'features.diagnostics.eagle-nvim.open-on-jump',
        { clear = true }
      ),
      pattern = 'VeryLazy',
      once = true,
      callback = function()
        -- Every jump opens the line's diagnostics, Neovim's ]d/[d/]D/[D and the severity jumps
        -- included; on_jump runs scheduled, and only once the jump succeeded
        vim.diagnostic.config({
          jump = {
            on_jump = function()
              vim.cmd.EagleWinLineDiagnostic()
            end,
          },
        })
      end,
    })
  end,

  opts = function()
    return {
      order = 3, -- LSP info comes first
      show_headers = false,
      keyboard = { enabled = true },
      mouse = { enabled = false },

      window = {
        border = 'rounded',
        max_height = UI.layout.inline_max_height,
        max_width = UI.layout.inline_max_width,
      },

      source_formatters = {
        ts = function(diagnostic)
          local ts_errors = require('features.diagnostics.eagle-nvim.pretty-ts-errors')
          return ts_errors.format(diagnostic)
        end,
      },

      render = {
        expand_separators = false,
        -- render-markdown hides the closing fence after eagle sizes the float, leaving a blank row
        concealed_fence_rows = 1,
        severity = {
          ERROR = { icon = Conf.icons.diagnostics.ERROR, hl = 'RenderMarkdownError' },
          WARN = { icon = Conf.icons.diagnostics.WARN, hl = 'RenderMarkdownWarn' },
          INFO = { icon = Conf.icons.diagnostics.INFO, hl = 'RenderMarkdownInfo' },
          HINT = { icon = Conf.icons.diagnostics.HINT, hl = 'RenderMarkdownHint' },
        },
      },

      on_open = function(eagle_win)
        popup.link(eagle_win, {
          name = 'Eagle',
          modes = { 'n', 'x' },
        })
      end,
    }
  end,
}
