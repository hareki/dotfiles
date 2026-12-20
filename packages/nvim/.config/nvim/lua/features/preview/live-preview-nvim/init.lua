-- [[ Previews Markdown, HTML, AsciiDoc and SVG files in the browser as they change ]]

local PREFIX = 'Live Preview: '

return {
  UI.which_key({
    specs = { '<leader>p', group = 'Live Preview' },
    rules = {
      pattern = 'live preview',
      icon = Conf.icons.tools.LIVE_PREVIEW,
      color = Conf.icons.colors.LIVE_PREVIEW,
    },
  }),

  {
    'hareki/live-preview.nvim',
    cmd = 'LivePreview',
    keys = {
      {
        '<leader>pp',
        function()
          local utils = require('features.preview.live-preview-nvim.utils')
          utils.start()
        end,
        desc = PREFIX .. 'Start',
      },
      {
        '<leader>pp',
        function()
          local utils = require('features.preview.live-preview-nvim.utils')
          utils.start_tree_node()
        end,
        desc = PREFIX .. 'Start File',
        ft = { 'NvimTree' },
      },
      {
        '<leader>pp',
        function()
          local utils = require('features.preview.live-preview-nvim.utils')
          utils.start_trouble_row()
        end,
        desc = PREFIX .. 'Start File',
        ft = { 'trouble' },
      },
      {
        '<leader>px',
        '<cmd>LivePreview close<cr>',
        desc = PREFIX .. 'Stop',
      },
      {
        '<leader>fP',
        function()
          local utils = require('features.preview.live-preview-nvim.utils')
          utils.pick()
        end,
        desc = PREFIX .. 'Find File',
      },
    },

    opts = function()
      return {
        sync_scroll = false,
      }
    end,

    config = function(_, opts)
      local utils = require('features.preview.live-preview-nvim.utils')
      utils.setup(opts)
    end,
  },
}
