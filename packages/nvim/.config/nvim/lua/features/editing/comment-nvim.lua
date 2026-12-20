-- [[ Toggles comments on lines and motions (gc, gb) ]]
return {
  'hareki/comment.nvim',
  dependencies = {
    'JoosepAlviste/nvim-ts-context-commentstring', -- Comment string of the language at the cursor
  },
  keys = {
    { 'gc', mode = { 'n', 'x' }, desc = 'Toggle Comment Linewise' },
    { 'gb', mode = { 'n', 'x' }, desc = 'Toggle Comment Blockwise' },
    { 'gcc', desc = 'Toggle Comment Line' },
    { 'gbc', desc = 'Toggle Comment Block' },
  },
  opts = function()
    local ts_context = require('ts_context_commentstring.integrations.comment_nvim')
    return {
      pre_hook = ts_context.create_pre_hook(),
    }
  end,
}
