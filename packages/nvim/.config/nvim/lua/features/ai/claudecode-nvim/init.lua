local PREFIX = 'Coding Agent: '

--- @module 'features.ai.claudecode-nvim.session'
local session = Defer.on_exported_call('features.ai.claudecode-nvim.session')
--- @module 'features.ai.claudecode-nvim.done'
local done = Defer.on_exported_call('features.ai.claudecode-nvim.done')

return {
  UI.which_key({
    specs = { '<leader>a', group = 'Coding Agent', mode = { 'n', 'x' } },
    rules = {
      pattern = 'coding agent',
      icon = Conf.icons.cmp_kinds.CodingAgent,
      color = Conf.icons.colors.CODING_AGENT,
    },
  }),

  -- The agent pane's Claude session rides in the nvim session, so the next nvim here resumes it
  {
    'auto-session',
    opts = {
      pre_restore_cmds = {
        function()
          local pane = require('features.ai.claudecode-nvim.pane')

          -- The restored session brings a Claude session of its own, for a pane of its own
          if pane.block() then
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
    -- Where the fork keeps what the agent pane needs (`rex_zoom`, `get_active_pane`), off its main
    branch = 'rex-agent-pane',
    cmd = 'ClaudeCode',
    init = function()
      -- The way to the agent pane takes the terminal's focus off nvim, the one sign nvim gets that
      -- the pane may show now
      vim.api.nvim_create_autocmd('FocusLost', {
        group = vim.api.nvim_create_augroup('features.ai.claudecode-nvim.finish-seen', {}),
        callback = done.look,
      })
    end,
    keys = {
      {
        -- Rex sends it for cmd+a, and takes nvim's pane back on the same key in the agent's
        -- (rex's `features/coding-agent.lua`)
        '<A-a>',
        '<cmd>ClaudeCodeFocus<cr>',
        desc = PREFIX .. 'Go to Pane',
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

    opts = {
      -- A function, so the start after an nvim session restore resumes the Claude session
      terminal_cmd = session.command,
      focus_after_send = true,
      -- The pane starts from Rex's environment, not nvim's: Claude's hooks find this nvim by it
      env = { NVIM = vim.v.servername },
      terminal = {
        provider = 'rex',
        -- The agent's pane and nvim's take turns filling the tab
        provider_opts = { rex_zoom = true },
      },
    },
  },
}
