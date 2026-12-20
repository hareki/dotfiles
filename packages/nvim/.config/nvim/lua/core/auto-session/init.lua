-- [[ Saves the session per directory on exit, and restores it on start ]]
return {
  UI.which_key({
    rules = { plugin = 'auto-session', icon = Conf.icons.tools.SESSION, color = 'green' },
  }),

  {
    'hareki/auto-session',
    lazy = false,
    priority = Conf.priority.CORE,
    init = function()
      local rex_resume = require('core.auto-session.rex-resume')

      vim.o.sessionoptions = 'buffers,curdir,folds'
      rex_resume.setup()
    end,

    keys = {
      {
        '<leader>fs',
        '<cmd>AutoSession search<cr>',
        desc = 'Find Session',
      },
    },

    opts = function()
      local rex_resume = require('core.auto-session.rex-resume')
      -- Function-valued so the session picker follows terminal resizes
      local picker_config = UI.layout.picker_fn('sm')

      --- @module "auto-session"
      --- @type AutoSession.Config
      return {
        suppressed_dirs = { '~/', '~/Downloads', '/' },
        -- `nvim <symlink>` lands on the real path (init.lua's cd), so match its session by that
        resolve_symlinks = true,
        no_restore_cmds = {
          --- @param is_startup boolean?
          function(is_startup)
            -- Started on a directory that has no session yet
            if not is_startup or vim.fn.isdirectory(vim.api.nvim_buf_get_name(0)) == 0 then
              return
            end

            -- Leftover buffer from opening a directory
            local buf = vim.api.nvim_get_current_buf()
            vim.bo[buf].buflisted = false
            vim.bo[buf].bufhidden = 'wipe'
            vim.wo[0][0].number = false
            vim.wo[0][0].relativenumber = false

            local api = require('nvim-tree.api')
            api.tree.open()
          end,
        },
        pre_save_cmds = {
          function()
            -- Keep buffers shown in any tabpage; Snacks.bufdelete only walks the listed ones
            Snacks.bufdelete({
              filter = function(buf)
                return not vim.bo[buf].modified and #vim.fn.win_findbuf(buf) == 0
              end,
            })
          end,
        },
        -- Not on SessionLoadPost, which fires while auto-session still counts a launch on files as
        -- one it does not save
        post_restore_cmds = { rex_resume.report },

        --- @type SessionLens
        session_lens = {
          picker = 'snacks',
          load_on_setup = false,
          picker_opts = {
            preview = false,
            layout = {
              width = picker_config.width,
              height = picker_config.height,
            },
          },

          --- @type SessionLensMappings
          mappings = {
            delete_session = { 'n', 'x' },
            alternate_session = { 'n', 's' }, -- Swapping between the current session and the last one
            copy_session = { 'n', 'y' },
          },
        },
      }
    end,
  },
}
