-- [[ Stops language servers once nvim sits unfocused for a while, and restarts them on return ]]
return {
  'hareki/garbage-day.nvim',
  event = 'VeryLazy',
  opts = {},
}
