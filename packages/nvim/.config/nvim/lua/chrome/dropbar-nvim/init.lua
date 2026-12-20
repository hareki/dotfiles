-- [[ Breadcrumbs in the winbar: the file's path, then the symbols around the cursor ]]
return {
  UI.catppuccin.integration('dropbar'), -- color_mode = false comes from catppuccin's defaults
  -- The other DropBarKind* groups come from the integration above
  UI.catppuccin(function(palette)
    return {
      DropBarIconTree = { fg = palette[Conf.icons.colors.TREE] },
      DropBarIconMauve = { fg = palette.mauve },
      DropBarIconYellow = { fg = palette.yellow },

      DropBarKindDir = { fg = palette.overlay2 },
      DropBarKindDirMenu = { fg = palette.blue },
      DropBarKindFileBar = { fg = palette.blue, bold = true },

      DropBarIconUIIndicator = { fg = palette.blue },

      DropBarMenuHoverEntry = { link = 'ListCursorLine' },
      DropBarMenuCurrentContext = { link = 'ListCursorLine' },
      DropBarMenuHoverIcon = { link = 'DropBarMenuIcon' }, -- Disable reversing color when hovering
    }
  end, 'dropbar.nvim'),

  UI.which_key({
    rules = { plugin = 'dropbar.nvim', icon = Conf.icons.tools.BREADCRUMB, color = 'mauve' },
  }),

  {
    'hareki/dropbar.nvim',
    event = 'VeryLazy',

    init = function()
      -- Reserve a winbar line till dropbar loads to prevent layout shifting
      vim.o.winbar = ' '
      -- The bar and its menus highlight the entry under the mouse
      vim.o.mousemoveevent = true
    end,

    keys = {
      {
        '<leader>b',
        function()
          local dropbar_api = require('dropbar.api')
          dropbar_api.pick()
        end,
        desc = 'Pick Breadcrumb Item',
      },
    },

    opts = function()
      local dropbar_utils = require('chrome.dropbar-nvim.utils')

      -- Static title bars for plugin UI buffers, by filetype
      local titles = {
        NvimTree = {
          icon = Conf.icons.tools.TREE,
          icon_hl = 'DropBarIconTree',

          name = ' File Tree',
        },
        ['codediff-history'] = {
          icon = Conf.icons.cmp_kinds.History .. ' ',
          icon_hl = 'DropBarIconMauve',

          name = 'Diff History',
        },
        ['codediff-explorer'] = {
          icon = Conf.icons.git.DIFF .. ' ',
          icon_hl = 'DropBarIconYellow',

          name = 'Diff Explorer',
        },
      }

      return {
        menu = {
          preview = false,
          win_configs = {
            border = 'rounded',
          },
        },
        icons = {
          ui = {
            menu = {
              indicator = ' ' .. Conf.icons.file_tree.COLLAPSED .. ' ',
            },
          },
          kinds = {
            symbols = {
              Folder = '',
              FolderMenu = Conf.icons.file_tree.FOLDER .. ' ',
              FolderEmptyMenu = Conf.icons.file_tree.FOLDER_EMPTY .. ' ',
              FolderOpenMenu = Conf.icons.file_tree.FOLDER_OPEN .. ' ',
            },
          },
        },

        -- https://github.com/Bekaboo/dropbar.nvim?tab=readme-ov-file#bar
        bar = {
          enable = dropbar_utils.enable,
          truncate = false,
          update_events = {
            -- The default's ModeChanged re-requests LSP symbols on every mode change (`yy`, `:`),
            -- when leaving insert mode is the only one that can follow a text change
            buf = {
              'FileChangedShellPost',
              'TextChanged',
              'InsertLeave',
            },
          },
          sources = function(buf, win)
            -- Some ft/bt can slip through the enable check because their ft/bt are set later (E.g. grug-far)
            if dropbar_utils.is_ignored(buf) then
              -- Cleared after the draw: this runs inside the winbar's own expression, where
              -- Neovim 0.13 goes on to write the click regions of the bar the clear just freed
              vim.schedule(function()
                if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf then
                  vim.wo[win].winbar = ''
                end
              end)
              return {}
            end

            local sources = require('dropbar.sources')

            local title = titles[vim.bo[buf].filetype]
            if title then
              return dropbar_utils.title_symbol(title)
            end

            local custom_path = {
              get_symbols = function(b, w, cursor)
                --- @type dropbar_symbol_t[]
                local syms = sources.path.get_symbols(b, w, cursor)
                if #syms > 0 then
                  -- Set a different highlight group for the last item (the file name) to avoid affecting other places
                  syms[#syms].name_hl = 'DropBarKindFileBar'
                end
                return syms
              end,
            }

            return {
              custom_path,
              vim.bo[buf].filetype == 'markdown' and sources.markdown or sources.lsp,
            }
          end,
        },

        sources = {
          path = {
            -- The path is walked up from the file, so this keeps its innermost segments
            max_depth = 5,

            filter = function(name)
              return name ~= '.DS_Store'
            end,
          },
          lsp = {
            max_depth = 6,
          },
        },
      }
    end,

    config = function(_, opts)
      -- Clear the placeholder first: dropbar's enable check reads it as claimed and never attaches
      vim.o.winbar = ''
      local dropbar = require('dropbar')
      dropbar.setup(opts)
    end,
  },
}
