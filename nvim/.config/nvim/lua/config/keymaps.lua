local map = vim.keymap.set

local function scroll_center(motion)
  local keys = vim.keycode(motion)
  return function()
    -- 'x' executes synchronously so the cursor position is updated before we
    -- decide whether centering is safe; mode (incl. visual) is preserved.
    vim.api.nvim_feedkeys(keys, 'nx', false)

    local win_height = vim.api.nvim_win_get_height(0)
    local last_line = vim.fn.line('$')
    local cursor_line = vim.fn.line('.')

    if last_line - cursor_line >= math.floor(win_height / 2) then
      vim.cmd.normal({ 'zz', bang = true })
    end
  end
end

-- Jumplist keys as no-ops in non-file buffers, decided per keypress: <C-i> is <Tab>, so a
-- buffer-local <Nop> set on BufEnter would also shadow a UI buffer's own <Tab> map
local function jumplist(key)
  return function()
    return vim.bo.buftype == '' and key or ''
  end
end

map('n', 'Q', '<cmd>q<cr>', { desc = 'Close Window' })

-- Fall back to native <CR> in nomodifiable buffers (help, man, checkhealth, ...), where
-- feeding `a` would raise E21, and in the command-line window, where it runs the command
map('n', '<CR>', function()
  if vim.bo.modifiable and vim.fn.win_gettype() ~= 'command' then
    return 'a<CR><Esc>'
  end
  return '<CR>'
end, { expr = true, desc = 'Insert Newline After Cursor' })
map('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Leave Terminal Mode' })

local mcursor_ns = vim.api.nvim_create_namespace('nvim.multicursor')

map('n', '<Esc>', function()
  -- With Neovim's cursors in the buffer, multicursor.nvim's <Esc>: 'follow' on first, then clear
  -- them (features/editing/multicursor/)
  if #vim.api.nvim_buf_get_extmarks(0, mcursor_ns, 0, -1, { limit = 1 }) > 0 then
    if vim.bo.follow then
      vim.api.nvim_buf_clear_namespace(0, mcursor_ns, 0, -1)
    else
      vim.bo.follow = true
    end
    return
  end

  UI.search.clear()
  vim.snippet.stop()

  -- noice lazy-loads nvim-notify, and nothing can be on screen before it does
  local notify = package.loaded['notify']
  if notify then
    -- `{ pending = true, silent = true }` would also drop queued notifications waiting for room
    notify.dismiss()
  end
end, { desc = 'Clear Cursors or Highlight and Notifications' })

-- In a Snacks terminal the first `qa` only closes it; elsewhere a second one would repeat the
-- 'confirm' prompt after a Cancel
map({ 'n', 'x' }, '<leader>qa', function()
  return vim.b.snacks_terminal and '<cmd>qa<cr><cmd>qa<cr>' or '<cmd>qa<cr>'
end, { expr = true, desc = 'Quit All' })

map({ 'n', 'x' }, '<PageUp>', scroll_center('<C-u>'), { desc = 'Scroll Up and Center' })
map({ 'n', 'x' }, '<PageDown>', scroll_center('<C-d>'), { desc = 'Scroll Down and Center' })

map('x', '<leader>t', "ygvgc']p", {
  remap = true,
  desc = 'Yank, Comment, Move Below, and Paste',
})

-- Keep the selection after indenting; not in Select mode, where a snippet placeholder types them
map('x', '<', '<gv', { desc = 'Indent Left' })
map('x', '>', '>gv', { desc = 'Indent Right' })

-- Better up/down: display lines unless a count above 1 is given (the typed count applies to
-- the returned keys). They run unmapped, since 'j'/'k' might be remapped for other purposes
map({ 'n', 'x' }, '<Down>', function()
  return vim.v.count1 == 1 and 'gj' or 'j'
end, { expr = true, desc = 'Down', silent = true })

map({ 'n', 'x' }, '<Up>', function()
  return vim.v.count1 == 1 and 'gk' or 'k'
end, { expr = true, desc = 'Up', silent = true })

map('n', 'yow', '<cmd>setlocal wrap!<cr>', { desc = 'Toggle Line Wrap' })

map('n', '<leader>l', '<cmd>Lazy<cr>', { desc = 'Plugin Manager' })
map('n', '<leader>-', '<cmd>split<cr>', { desc = 'Split Window Below' })
map('n', '<leader>\\', '<cmd>vsplit<cr>', { desc = 'Split Window Right' })

-- Jumplist
map('n', '<C-o>', jumplist('<C-o>'), { expr = true, desc = 'Jumplist Back' })
map('n', '<C-i>', jumplist('<C-i>'), { expr = true, desc = 'Jumplist Forward' })

-- Buffer (Neovim's own ]b/[b/]B/[B take counts; config/builtin-keymaps.lua titles them)
map(
  { 'i', 'x', 'n', 's' },
  '<A-r>',
  '<cmd>edit!<cr>',
  { desc = 'Reload Current Buffer', silent = true }
)
