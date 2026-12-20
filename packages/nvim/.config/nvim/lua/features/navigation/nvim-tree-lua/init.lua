-- [[ File tree ]]

local UI_NAME = 'File Tree'

--- @module 'nvim-tree.api'
local api = Defer.on_index('nvim-tree.api')

return {
  UI.catppuccin.integration('nvimtree'),
  UI.catppuccin(function(palette)
    local sub_palette = UI.catppuccin.get_palette('latte')

    return {
      NvimTreeNormal = { link = 'Normal' },
      NvimTreeCursorLineNr = { link = 'CursorLine' },

      NvimTreeRootFolder = { fg = palette.overlay2 },
      NvimTreeSymlink = { fg = palette.blue },
      NvimTreeExecFile = {},

      NvimTreeGitStagedIcon = { fg = sub_palette.yellow },
      NvimTreeGitMergeIcon = { fg = palette.yellow },

      NvimTreeCutHL = { bg = palette.maroon, fg = palette.base },
      NvimTreeCopiedHL = { bg = palette.surface2, fg = palette.text },

      NvimTreeLiveFilterPrefix = { fg = palette.yellow },
    }
  end, 'nvim-tree.lua'),

  UI.which_key({
    rules = {
      plugin = 'nvim-tree.lua',
      icon = Conf.icons.tools.TREE,
      color = Conf.icons.colors.TREE,
    },
  }),

  {
    'hareki/nvim-tree-preview.lua', -- Previews the file under the tree's cursor in a float
    dependencies = {
      'nvim-lua/plenary.nvim', -- Lua utility library
    },

    opts = function()
      local tree = require('features.navigation.nvim-tree-lua.utils')

      return {
        show_title = false,
        zindex = Conf.zindex.TREE_PREVIEW,
        image_preview = { enable = true },

        keymaps = {
          ['q'] = tree.close_all,
          ['<C-t>'] = tree.switch_to_side,
          ['B'] = function()
            api.tree.focus()
            tree.toggle_preview()
          end,
          ['<CR>'] = tree.create_node_action('toggle'),
        },

        win_position = {
          col = function()
            return tree.preview_geometry().col
          end,
          row = function()
            return tree.preview_geometry().row
          end,
        },

        calculate_win_size = function()
          local geometry = tree.preview_geometry()
          return { width = geometry.width, height = geometry.height }
        end,
      }
    end,
  },
  {
    'hareki/nvim-tree.lua',
    keys = {
      {
        '<leader>e',
        function()
          local tree = require('features.navigation.nvim-tree-lua.utils')
          tree.toggle()
        end,
        desc = UI_NAME,
      },
    },

    opts = function()
      local tree = require('features.navigation.nvim-tree-lua.utils')

      return {
        hijack_cursor = true, -- Keep cursor on the first letter of filename
        actions = {
          open_file = {
            window_picker = {
              enable = false, -- Skips the prompt of where to put the file where there're multiple windows
            },
          },
        },

        -- Hijack directories ourselves for the floating view to work correctly
        hijack_directories = {
          enable = false,
        },
        live_filter = {
          prefix = Conf.picker.PROMPT_PREFIX,
          always_show_folders = false,
        },
        update_focused_file = {
          enable = true,
        },
        filters = {
          git_ignored = false,
          custom = { '^\\.DS_Store$' },
        },
        git = {
          show_on_dirs = false,
        },
        diagnostics = {
          enable = true,
          icons = {
            error = Conf.icons.diagnostics.ERROR,
            warning = Conf.icons.diagnostics.WARN,
            info = Conf.icons.diagnostics.INFO,
            hint = Conf.icons.diagnostics.HINT,
          },
        },
        renderer = {
          root_folder_label = tree.format_root_label,
          special_files = {},
          icons = {
            show = {
              folder_arrow = false,
            },
            git_placement = 'after',
            diagnostics_placement = 'after',
            bookmarks_placement = 'after',
            glyphs = {
              bookmark = vim.trim(Conf.icons.file_tree.SELECTED),
              folder = {
                default = Conf.icons.file_tree.FOLDER,
                open = Conf.icons.file_tree.FOLDER_OPEN,
                empty = Conf.icons.file_tree.FOLDER_EMPTY,
                empty_open = Conf.icons.file_tree.FOLDER_EMPTY_OPEN,
                symlink = Conf.icons.file_tree.FOLDER_SYMLINK,
                symlink_open = Conf.icons.file_tree.FOLDER_SYMLINK,
              },
              git = {
                unstaged = Conf.icons.git.UNSTAGED,
                staged = Conf.icons.git.STAGED,
                unmerged = Conf.icons.git.UNMERGED,
                renamed = Conf.icons.git.RENAMED,
                untracked = Conf.icons.git.UNTRACKED,
                deleted = Conf.icons.git.DELETED,
                ignored = Conf.icons.git.IGNORED,
              },
            },
          },
        },

        view = {
          signcolumn = 'no',
          statuscolumn = ' ',
          side = 'right',
          -- Width when not in float mode
          width = function()
            return UI.layout.side_panel_width('md')
          end,

          float = {
            -- `enable` is set by tree.setup() from the current position
            -- Replaced by tree.close_on_focus_loss, which spares floats
            quit_on_focus_loss = false,
            open_win_config = function()
              return vim.tbl_extend('force', tree.float_geometry(), {
                title = string.format(' %s ', UI_NAME),
                title_pos = 'center',
                border = 'rounded',
                relative = 'editor',
                zindex = Conf.zindex.TREE,
              })
            end,
          },
        },
        help = { border = 'rounded' },

        on_attach = function(tree_bufnr)
          local keymap = require('utils.keymap')
          local map = keymap.buf_mapper(tree_bufnr, { prefix = UI_NAME .. ': ', nowait = true })

          -- Unfocused, the full line marks the current file (update_focused_file holds the cursor
          -- there): a number-only cursorline would paint just the statuscolumn cell
          vim.b[tree_bufnr].cursorline_keep_full = true

          map('n', '<C-t>', tree.switch_to_side, 'Switch to Side')

          map('n', '<Tab>', tree.toggle_focus, 'Toggle Preview Focus')

          map('n', 'q', tree.close_all, 'Close')
          map('n', 'B', tree.toggle_preview, 'Toggle Preview')

          map('n', 'c', api.fs.copy.node, 'Copy')
          map('n', 'x', api.fs.cut, 'Cut')
          map('n', 'p', api.fs.paste, 'Paste')
          map('n', 'N', api.fs.create, 'Create File or Directory')

          map('n', 'f', function()
            tree.toggle_preview(false)
            api.filter.live.start()
          end, 'Live Filter: Start')
          map('n', '<Esc>', function()
            api.filter.live.clear()
            UI.search.clear()
          end, 'Clear Live Filter and Search Highlights')

          map('n', 'd', api.fs.trash, 'Trash')
          map('n', 'D', api.fs.remove, 'Remove')
          map('n', 'y', api.fs.copy.filename, 'Copy Name')
          map('n', 'r', api.fs.rename, 'Rename')

          map('n', 'R', function()
            local node = api.tree.get_node_under_cursor()
            if not node then
              return
            end

            vim.system({ 'open', '-R', node.absolute_path })
          end, 'Reveal in Finder')

          map('n', 'Y', api.fs.copy.absolute_path, 'Copy Absolute Path')

          map('n', '<Right>', tree.create_node_action('expand'), 'Expand Node')
          map('n', '<S-Right>', api.tree.expand_all, 'Expand All Nodes')
          map('n', '<Left>', tree.create_node_action('collapse'), 'Collapse Node')
          map('n', '<S-Left>', api.tree.collapse_all, 'Collapse All Nodes')
          map('n', { '<CR>', 'e' }, tree.create_node_action('toggle'), 'Open File/Toggle Folder')
          map('n', '<LeftRelease>', tree.open_clicked_node, 'Open Clicked Node')
          -- A repeated press would start a Visual selection
          map(
            'n',
            { '<2-LeftMouse>', '<3-LeftMouse>', '<4-LeftMouse>' },
            '<Nop>',
            'Ignore Repeated Clicks'
          )
          map('n', 'g?', api.tree.toggle_help, 'Toggle Help')

          map('n', '<C-n>', tree.create_mark_action('<Down>'), 'Bookmark and Next')
          map('n', '<C-p>', tree.create_mark_action('<Up>'), 'Bookmark and Previous')
          map('n', 'M', api.filter.no_bookmark.toggle, 'Toggle Bookmark Filter')
          map('n', 'bd', api.marks.bulk.trash, 'Trash Bookmarked')
          map('n', 'bt', api.marks.bulk.delete, 'Delete Bookmarked')
          map('n', 'bm', api.marks.bulk.move, 'Move Bookmarked')
          map('n', '<A-r>', api.tree.reload, 'Refresh')
        end,
      }
    end,

    config = function(_, opts)
      local tree = require('features.navigation.nvim-tree-lua.utils')

      vim.api.nvim_create_autocmd('VimResized', {
        group = vim.api.nvim_create_augroup(
          'features.navigation.nvim-tree-lua.resize',
          { clear = true }
        ),
        callback = tree.resize,
      })

      -- No completion in the live filter prompt: blink.cmp stays off where b:completion is false
      vim.api.nvim_create_autocmd('FileType', {
        group = vim.api.nvim_create_augroup(
          'features.navigation.nvim-tree-lua.filter-no-completion',
          { clear = true }
        ),
        pattern = 'NvimTreeFilter',
        callback = function(event)
          vim.b[event.buf].completion = false
        end,
      })

      UI.float.on_focus_loss(
        vim.api.nvim_create_augroup(
          'features.navigation.nvim-tree-lua.focus-loss',
          { clear = true }
        ),
        tree.close_on_focus_loss
      )

      -- Subscribed here, not on User NvimTreeSetup: switch_position() re-runs setup(), re-firing
      -- that event while old subscriptions persist, so every switch would stack another handler
      local events = api.events
      events.subscribe(events.Event.NodeRenamed, function(data)
        Snacks.rename.on_rename_file(data.old_name, data.new_name)
      end)

      -- TreeAttachedPost fires per open (the buffer is bufhidden=wipe), matching the watcher's
      -- lifetime; tree.toggle() misses direct api.tree.open() calls, and on_attach runs for help too
      events.subscribe(events.Event.TreeAttachedPost, tree.watch_preview)

      tree.setup(opts)
    end,
  },
}
