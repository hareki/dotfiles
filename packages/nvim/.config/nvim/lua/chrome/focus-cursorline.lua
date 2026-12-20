-- [[ Moves the cursor line to the focused window (UI.cursorline); others keep only its number ]]
return {
  'focus-cursorline',
  virtual = true,
  event = 'VeryLazy',

  init = function()
    vim.o.cursorline = true
  end,

  config = function()
    UI.cursorline.follow_focus()
  end,
}
