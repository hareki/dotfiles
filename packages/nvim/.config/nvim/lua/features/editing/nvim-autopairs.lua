-- [[ Closes brackets and quotes as they are typed ]]
return {
  'windwp/nvim-autopairs',
  event = 'InsertEnter',
  opts = function()
    return {
      disable_filetype = { 'vim', 'snacks_picker_input' },

      -- https://github.com/windwp/nvim-autopairs?tab=readme-ov-file#treesitter
      check_ts = true,
      ts_config = {
        lua = { 'string' },
        javascript = { 'template_string' },
      },
    }
  end,
}
