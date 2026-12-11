local PREFIX = 'Multicursor: '

--- @module 'features.editing.multicursor.utils'
local utils = Defer.on_exported_call('features.editing.multicursor.utils')

-- Neovim's own cursors on the keys multicursor.nvim had. 'follow' stands in for its enabled
-- cursors, the ones moving with the main cursor
return {
  UI.catppuccin(function(palette)
    local follow_fg = palette.green
    local nofollow_fg = palette.red
    local follow_bg = UI.color.blend_hex(palette.mantle, follow_fg)
    local nofollow_bg = UI.color.blend_hex(palette.mantle, nofollow_fg)

    return {
      -- Relinked to the current buffer's 'follow' by utils.sync()
      MCursor = { link = 'MCursorNoFollow' },
      MCursorFollow = { bg = follow_bg, fg = follow_fg },
      MCursorNoFollow = { bg = nofollow_bg, fg = nofollow_fg },
    }
  end),

  UI.which_key({
    specs = {
      { '<leader>m', group = 'Multicursor' },
    },

    rules = { pattern = 'multicursor', icon = Conf.icons.tools.MULTICURSOR, color = 'blue' },
  }),

  {
    'multicursor',
    virtual = true,
    event = 'VeryLazy',
    keys = {
      {
        '<C-n>',
        function()
          utils.match(1, true)
        end,
        desc = PREFIX .. 'Add Next Match Cursor',
        mode = { 'n', 'x' },
      },
      {
        '<C-S-n>',
        function()
          utils.match(1, false)
        end,
        desc = PREFIX .. 'Skip Next Match Cursor',
        mode = { 'n', 'x' },
      },
      {
        '<C-p>',
        function()
          utils.match(-1, true)
        end,
        desc = PREFIX .. 'Add Previous Match Cursor',
        mode = { 'n', 'x' },
      },
      {
        '<C-S-p>',
        function()
          utils.match(-1, false)
        end,
        desc = PREFIX .. 'Skip Previous Match Cursor',
        mode = { 'n', 'x' },
      },
      {
        '<C-Up>',
        function()
          utils.line(-1, true)
        end,
        desc = PREFIX .. 'Add Previous Line Cursor',
      },
      {
        '<C-Down>',
        function()
          utils.line(1, true)
        end,
        desc = PREFIX .. 'Add Next Line Cursor',
      },
      {
        '<C-Left>',
        function()
          utils.line(-1, false)
        end,
        desc = PREFIX .. 'Skip Previous Line Cursor',
      },
      {
        '<C-Right>',
        function()
          utils.line(1, false)
        end,
        desc = PREFIX .. 'Skip Next Line Cursor',
      },
      -- The rex config sends <F37> for <C-m>, which Neovim would otherwise read as <CR>. Neovim's
      -- own Q, which config/keymaps.lua gives to closing windows
      { '<F37>', 'Q', desc = PREFIX .. 'Toggle Cursor' },
      { '<F37>', 'Q', desc = PREFIX .. 'Add Cursor on Each Line', mode = 'x' },
    },

    config = function()
      -- multicursor.nvim's keymap layer: keys a buffer has while it has cursors
      --- @type features.editing.multicursor.utils.LayerKey[]
      local layer = {
        { 'n', '<leader>mx', utils.delete_cursor, { desc = PREFIX .. 'Delete Cursor' } },
        {
          'n',
          '<Esc>',
          function()
            if vim.bo.follow then
              utils.clear_cursors()
            else
              vim.bo.follow = true
            end
          end,
          { desc = PREFIX .. 'Enable Follow or Clear Cursors' },
        },
      }

      vim.api.nvim_create_autocmd('CmdAtom', {
        group = vim.api.nvim_create_augroup('features.editing.multicursor.layer', { clear = true }),
        callback = function()
          utils.sync(layer)
        end,
      })
    end,
  },
}
