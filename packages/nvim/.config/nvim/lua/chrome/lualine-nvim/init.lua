-- [[ Statusline ]]
return {
  'nvim-lualine/lualine.nvim',

  event = 'VeryLazy',

  init = function()
    local opt = vim.o

    -- An empty statusline till lualine loads, to prevent layout shifting
    opt.statusline = ' '

    if vim.fn.argc(-1) > 0 then
      return
    end

    -- Hide it on the starter page; stdin sessions (`git diff | nvim -`) report argc 0 too
    opt.laststatus = 0
    vim.api.nvim_create_autocmd({ 'StdinReadPre', 'BufReadPre', 'BufNewFile', 'TermOpen' }, {
      group = vim.api.nvim_create_augroup(
        'chrome.lualine-nvim.starter-statusline',
        { clear = true }
      ),
      once = true,
      callback = function()
        opt.laststatus = 3
      end,
    })
  end,

  opts = function()
    local buffer_status = require('chrome.lualine-nvim.components.buffer-status')
    local macro = require('chrome.lualine-nvim.components.macro')
    local mode = require('chrome.lualine-nvim.components.mode')

    local host = UI.integration.host
    -- A tool's editor names that tool where the repo name sits
    local origin = host and require('chrome.lualine-nvim.components.host')
      or require('chrome.lualine-nvim.components.repo-name')

    -- A feature's piece sits with the feature; the sections below only place it
    local harpoon = require('features.navigation.harpoon.statusline')
    local diff = require('features.git.gitsigns-nvim.statusline')
    local tab = require('features.search.snacks-nvim.statusline')
    local snacks_image = require('features.preview.snacks-nvim.statusline')
    local live_preview = require('features.preview.live-preview-nvim.statusline')
    local coding_agent = require('features.ai.claudecode-nvim.statusline')
    local diagnostics = require('features.diagnostics.vim-diagnostic.statusline')

    local palette = UI.catppuccin.get_palette()

    local lualine_utils = require('chrome.lualine-nvim.utils')
    local create_wrapper = lualine_utils.create_styling_wrapper
    local wrap = lualine_utils.wrap_component
    local flatten = lualine_utils.flatten_section
    local separator = lualine_utils.separator

    local color_reset = { fg = palette.subtext1, bg = 'none' }

    return {
      options = {
        -- Modes without an entry fall back to normal
        theme = { normal = { a = color_reset, b = color_reset, c = color_reset } },
        -- Not derived from vim.o.laststatus, which init() may have temporarily set to 0
        globalstatus = true,
        refresh = { refresh_time = 33 }, -- ~30fps
        padding = { left = 0, right = 0 },
        section_separators = { left = '', right = '' },
        component_separators = { left = '', right = '' },
      },

      sections = {
        lualine_a = flatten(
          {
            'mode',
            separator = separator,
            fmt = string.lower,
            icon = {
              Conf.icons.misc.NEOVIM .. ' ',
              color = mode.icon_color,
            },
            color = mode.color,
          },

          -- A tool's editor leaves the pins out: reading them loads harpoon, which starts a pin
          -- list file for the cwd, and the other pieces load nothing
          host and {} or wrap(harpoon, 'primary-left'),

          create_wrapper({
            comp = 'diff',
            type = 'secondary-left',
            symbols = diff.symbols,
            source = diff.source,
          }),

          create_wrapper({
            comp = 'branch',
            type = 'secondary-left',
            icon = Conf.icons.git.BRANCH,
          }),

          wrap(macro, 'secondary-left'),

          create_wrapper({
            comp = buffer_status,
            type = 'secondary-left',
          })
        ),

        lualine_b = {},
        lualine_c = {},
        lualine_x = {},
        lualine_y = {},

        lualine_z = flatten(
          wrap(coding_agent, 'secondary-right'),
          wrap(snacks_image, 'secondary-right'),
          wrap(live_preview, 'secondary-right'),

          create_wrapper({
            comp = 'diagnostics',
            type = 'secondary-right',
            symbols = diagnostics.symbols,
            sections = diagnostics.sections,
            sources = diagnostics.sources,
          }),

          wrap(tab, 'primary-right'),
          wrap(origin, 'primary-right', { margin = { left = 0, right = 0 } })
        ),
      },
    }
  end,

  config = function(_, opts)
    local lualine = require('lualine')

    -- lualine.setup turns laststatus on, starter page or not
    local laststatus = vim.o.laststatus
    lualine.setup(opts)
    vim.o.laststatus = laststatus
  end,
}
