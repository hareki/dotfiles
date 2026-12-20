-- [[ Detects tabstop and shiftwidth from the file's indentation ]]
return {
  'NMAC427/guess-indent.nvim',
  event = { 'BufReadPost', 'BufNewFile' },
  opts = {},
}
