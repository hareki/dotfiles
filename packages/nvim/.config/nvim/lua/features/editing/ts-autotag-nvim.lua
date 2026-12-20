-- [[ Closes and renames paired HTML and JSX tags ]]

local filetypes = Conf.filetypes.WITH_TAGS

return {
  'tronikelis/ts-autotag.nvim',
  ft = filetypes,
  opts = function()
    return {
      auto_rename = {
        enabled = true,
      },
      filetypes = filetypes,
    }
  end,
}
