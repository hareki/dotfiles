local PREFIX = 'Coding Agent: '

--- @module 'features.ai.claudecode-nvim.session'
local session = Defer.on_exported_call('features.ai.claudecode-nvim.session')
--- @module 'features.ai.claudecode-nvim.pane-title'
local pane_title = Defer.on_exported_call('features.ai.claudecode-nvim.pane-title')

return {
  UI.which_key({
    specs = { '<leader>a', group = 'Coding Agent', mode = { 'n', 'x' } },
    rules = {
      pattern = 'coding agent',
      icon = Conf.icons.cmp_kinds.CodingAgent,
      color = Conf.icons.colors.CODING_AGENT,
    },
  }),

  -- The panel's Claude session rides in the nvim session, so the next nvim here resumes it
  {
    'auto-session',
    opts = {
      pre_restore_cmds = {
        function()
          local panel = require('features.ai.claudecode-nvim.panel')

          -- The restore wipes every buffer, and claudecode.nvim reports the Claude a wipe stops as
          -- failed; its own close reports nothing
          if panel.buf() then
            vim.cmd.ClaudeCodeClose()
          end
        end,
        session.forget,
      },
      save_extra_data = session.save,
      restore_extra_data = session.restore,
    },
  },

  {
    'hareki/claudecode.nvim',
    cmd = 'ClaudeCode',
    init = function()
      local group = vim.api.nvim_create_augroup('features.ai.claudecode-nvim.pane-title', {})

      -- Showing or hiding the panel moves focus, but a panel closing unfocused (its Claude exited)
      -- does not
      vim.api.nvim_create_autocmd({ 'WinEnter', 'WinClosed' }, {
        group = group,
        callback = function()
          -- claudecode.nvim tracks a new panel's terminal only once its open returns, after
          -- WinEnter
          vim.schedule(pane_title.sync)
        end,
      })
      vim.api.nvim_create_autocmd('VimLeavePre', {
        group = group,
        callback = pane_title.release,
      })
    end,
    keys = {
      {
        '<A-a>',
        function()
          local terminals = require('core.snacks-nvim.terminals')
          local panel = require('features.ai.claudecode-nvim.panel')

          terminals.hide_others(panel.buf())
          vim.cmd.ClaudeCode()
        end,
        desc = PREFIX .. 'Toggle',
        mode = { 'n', 'x', 't', 'i' },
      },
      {
        '<leader>as',
        '<cmd>ClaudeCodeAdd %<cr>',
        desc = PREFIX .. 'Add Current Buffer',
      },
      {
        '<leader>as',
        '<cmd>ClaudeCodeTreeAdd<cr>',
        desc = PREFIX .. 'Add File',
        ft = { 'NvimTree', 'trouble' },
      },
      {
        '<leader>as',
        '<cmd>ClaudeCodeSend<cr>',
        mode = 'x',
        desc = PREFIX .. 'Add Selection',
      },
      {
        '<leader>aa',
        '<cmd>ClaudeCodeDiffAccept<cr>',
        desc = PREFIX .. 'Accept Diff',
      },
      {
        '<leader>ad',
        '<cmd>ClaudeCodeDiffDeny<cr>',
        desc = PREFIX .. 'Deny Diff',
      },
    },

    opts = function()
      local terminals = require('core.snacks-nvim.terminals')

      return {
        -- A function, so the start after an nvim session restore resumes the Claude session
        terminal_cmd = session.command,
        focus_after_send = true,
        terminal = {
          provider = 'snacks',
          --- @module "snacks"
          --- @type snacks.win.Config | {}
          snacks_win_opts = terminals.win_config({
            title = ' Coding Agent ',
            position = 'float',
          }),
        },
      }
    end,
  },
}
