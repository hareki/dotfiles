-- [[ Completion engine ]]
return {
  UI.catppuccin.integration('blink_cmp'),
  UI.catppuccin(function(palette)
    return {
      BlinkCmpKindRenderMD = { fg = palette.text },
      BlinkCmpKindHistory = { fg = palette.mauve },
      BlinkCmpKindSpell = { fg = palette.teal },
      BlinkCmpLabelMatch = { fg = palette.blue },
      BlinkCmpKindRipgrepGit = { fg = palette.red },
      BlinkCmpLabel = { fg = palette.text },
      BlinkCmpKindVariable = { link = '@variable' },
    }
  end, 'blink.cmp'),

  {
    'saghen/blink.compat', -- Runs nvim-cmp sources in blink.cmp
    opts = {},
  },
  {
    'saghen/blink.cmp',
    version = '*', -- Use a release tag to download pre-built binaries
    event = { 'InsertEnter', 'CmdlineEnter' },
    dependencies = {
      'dmitmel/cmp-cmdline-history', -- Source of cmdline history, run through blink.compat

      'xieyonn/blink-cmp-dat-word', -- Source of dictionary words
      'hareki/blink-ripgrep.nvim', -- Source of the words in the project's files
      'disrupted/blink-cmp-conventional-commits', -- Source of conventional commit types
    },

    opts = function()
      local completion = require('features.completion.blink-cmp.config.completion')
      local keymap = require('features.completion.blink-cmp.config.keymap')
      local sources = require('features.completion.blink-cmp.config.sources')

      return {
        signature = { enabled = true, window = { border = 'rounded' } },
        appearance = { kind_icons = Conf.icons.cmp_kinds },

        sources = sources.default,
        completion = completion.default,
        keymap = keymap.default,

        cmdline = {
          sources = sources.cmdline,
          completion = completion.cmdline,
          keymap = keymap.cmdline,
        },
      }
    end,
  },
}
