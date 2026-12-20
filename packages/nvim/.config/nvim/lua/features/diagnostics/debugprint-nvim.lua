-- [[ Inserts debug print statements, then finds, comments out or deletes them all at once ]]

local PREFIX = 'Debug Prints: '

--- @module 'debugprint'
local debugprint = Defer.on_exported_call('debugprint')

--- @module 'debugprint.printtag_operations'
local debugprint_ops = Defer.on_exported_call('debugprint.printtag_operations')

return {
  UI.which_key({
    specs = { '<leader>?', group = 'Debug' },
    rules = { plugin = 'debugprint.nvim', icon = Conf.icons.tools.DEBUG, color = 'red' },
  }),

  {
    'andrewferrier/debugprint.nvim',
    keys = {
      {
        '<leader>f?',
        '<cmd>Debugprint search<cr>',
        desc = PREFIX .. 'Find',
      },
      {
        '<leader>?r',
        '<cmd>Debugprint resetcounter<cr>',
        desc = PREFIX .. 'Reset Counter',
      },
      {
        '<leader>?d',
        '<cmd>Debugprint delete<cr>',
        desc = PREFIX .. 'Delete All',
      },
      {
        '<leader>?t',
        '<cmd>Debugprint commenttoggle<cr>',
        desc = PREFIX .. 'Toggle Comments',
      },
      {
        '<leader>?v',
        function()
          debugprint.debugprint({
            variable = true,
          })
        end,
        desc = PREFIX .. 'Put Variable Below',
      },
      {
        '<leader>?V',
        function()
          debugprint.debugprint({
            variable = true,
            surround = true,
          })
        end,
        desc = PREFIX .. 'Put Variable Surround',
      },
      {
        '<leader>?p',
        function()
          debugprint.debugprint({})
        end,
        desc = PREFIX .. 'Put Plain Text Below',
      },
      { '[g', debugprint_ops.jump_prev_debug_print, desc = PREFIX .. 'Previous Print' },
      { ']g', debugprint_ops.jump_next_debug_print, desc = PREFIX .. 'Next Print' },
      { '[G', debugprint_ops.jump_first_debug_print, desc = PREFIX .. 'First Print' },
      { ']G', debugprint_ops.jump_last_debug_print, desc = PREFIX .. 'Last Print' },
    },

    opts = function()
      local js_like = {
        left = 'console.log("',
        right = '")',
        mid_var = '", ',
        right_var = ')',
      }

      local filetypes = {}
      for _, ft in ipairs(Conf.filetypes.JS_ALL) do
        filetypes[ft] = js_like
      end

      return {
        picker = 'snacks.picker',
        highlight_lines = false,
        filetypes = filetypes,

        -- Turn off all keymaps by default for performance reasons (mapping overhead + can't lazy load)
        -- Also, I want to customize the descriptions
        keymaps = {
          insert = {
            plain = false,
            variable = false,
          },
          visual = {
            variable_below = false,
            variable_above = false,
          },

          normal = {
            plain_below = false,
            plain_above = false,

            variable_below = false,
            variable_above = false,
            variable_below_alwaysprompt = false,
            variable_above_alwaysprompt = false,

            surround_plain = false,
            surround_variable = false,
            surround_variable_alwaysprompt = false,

            textobj_below = false,
            textobj_above = false,
            textobj_surround = false,

            toggle_comment_debug_prints = false,
            delete_debug_prints = false,

            jump_prev_debug_print = false,
            jump_next_debug_print = false,
            jump_first_debug_print = false,
            jump_last_debug_print = false,
          },
        },
      }
    end,
  },
}
