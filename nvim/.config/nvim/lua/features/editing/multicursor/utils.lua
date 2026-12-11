--- Neovim's own cursors (`:help multicursor`), driven the way multicursor.nvim was: the main cursor
--- leaves a cursor behind as it moves, and a buffer with cursors gets a layer of keys
---
--- The keys that move the main cursor do nothing while `v:cascading`: with 'follow' on, Neovim
--- replays them at every cursor, which would move those too
--- @class features.editing.multicursor.utils
local M = {}

--- @alias features.editing.multicursor.utils.LayerKey [string, string, function, vim.keymap.set.Opts] mode, lhs, rhs, opts

local ns = vim.api.nvim_create_namespace('nvim.multicursor')

--- @param buf integer
--- @return boolean
local function has_cursors(buf)
  return #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { limit = 1 }) > 0
end

--- Leave a cursor where the main one stands. The first of a session turns 'follow' on, as
--- multicursor.nvim's cursors started out enabled
local function add_cursor()
  if not has_cursors(0) then
    vim.bo.follow = true
  end

  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  vim.api.nvim_buf_set_extmark(0, ns, row - 1, col, {})
end

--- The pattern of the word under the cursor, and where that word starts
--- @return string? pattern Nil off a word
--- @return [integer, integer] start (1,0)-indexed
local function word_match()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local found = vim.fn.matchstrpos(line, string.format([[\k*\%%%dc\k\+]], col + 1))
  local word, start_col = found[1], found[2]

  return word ~= '' and [[\V\C\<]] .. vim.fn.escape(word, [[\]]) .. [[\>]] or nil,
    { row, start_col }
end

--- The pattern of the Visual selection, and where it starts, leaving Visual mode
--- @return string pattern
--- @return [integer, integer] start (1,0)-indexed
local function selection_match()
  local mode = vim.fn.mode()
  local lines = vim.fn.getregion(vim.fn.getpos('v'), vim.fn.getpos('.'), { type = mode })
  vim.cmd.normal({ vim.keycode('<Esc>'), bang = true })

  local escaped = vim.tbl_map(function(line)
    return vim.fn.escape(line, [[\]])
  end, lines)
  local start = vim.api.nvim_buf_get_mark(0, '<')
  if mode == 'V' then
    start[2] = 0
  end

  -- Whole lines for a line selection, or an empty line's, which would otherwise match anywhere
  local text = table.concat(escaped, [[\n]])
  if mode == 'V' or text == '' then
    text = [[\^]] .. text .. [[\$]]
  end

  return [[\V\C]] .. text, start
end

--- Move the main cursor [count] matches on, of the word under it or of the Visual selection, which
--- the main cursor and every other one then select. A blockwise selection is no run of text to match
--- @param direction 1|-1
--- @param add boolean Leave a cursor on each match the main cursor moves from
function M.match(direction, add)
  local mode = vim.fn.mode()
  if vim.v.cascading or mode == '\22' then
    return
  end

  local visual = mode == 'v' or mode == 'V'
  local pattern, start
  if visual then
    pattern, start = selection_match()
  else
    pattern, start = word_match()
  end
  if not pattern then
    return
  end

  vim.api.nvim_win_set_cursor(0, start)
  for _ = 1, vim.v.count1 do
    local row, col = unpack(vim.fn.searchpos(pattern, direction == -1 and 'bn' or 'n'))
    local here = vim.api.nvim_win_get_cursor(0)
    -- No other match: a cursor left here would hide under the main one and keep the layer on
    if row == 0 or (row == here[1] and col - 1 == here[2]) then
      break
    end

    if add then
      add_cursor()
    end
    vim.api.nvim_win_set_cursor(0, { row, col - 1 })
  end

  if visual then
    vim.fn.setreg('/', pattern)
    -- Typed, so gn opens the Visual sequence that replays at every cursor: each one selects the
    -- match it stands on, linewise again after a line selection
    vim.api.nvim_feedkeys(mode == 'V' and 'gnV' or 'gn', 'nt', false)
  end
end

--- Move the main cursor [count] lines down or up
--- @param direction 1|-1
--- @param add boolean Leave a cursor on each line the main cursor moves from
function M.line(direction, add)
  if vim.v.cascading then
    return
  end

  for _ = 1, vim.v.count1 do
    local row = vim.api.nvim_win_get_cursor(0)[1] + direction
    if row < 1 or row > vim.api.nvim_buf_line_count(0) then
      return
    end

    if add then
      add_cursor()
    end
    vim.cmd.normal({ direction == 1 and 'j' or 'k', bang = true })
  end
end

--- Remove the cursors at the main cursor's position
local function delete_under_main()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local pos = { row - 1, col }
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, pos, pos, {})) do
    vim.api.nvim_buf_del_extmark(0, ns, mark[1])
  end
end

--- Drop the main cursor, as multicursor.nvim's deleteCursor: the main cursor takes the next
--- cursor's place, which it removes. A cursor the main one stands on (after ]C or Q) goes first,
--- or the drop would only swap the two, and ]C would jump to the last session's once none is left
function M.delete_cursor()
  if vim.v.cascading then
    return
  end

  delete_under_main()
  if has_cursors(0) then
    vim.cmd.normal({ ']C', bang = true })
    delete_under_main()
  end
end

--- Clear the current buffer's cursors, as `CTRL-L` does
function M.clear_cursors()
  vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
end

--- Set `layer` in the current buffer while it has cursors and take it out after, skipping a key the
--- buffer maps itself (a popup's <Esc>), then color the cursors by the buffer's 'follow'
--- @param layer features.editing.multicursor.utils.LayerKey[]
function M.sync(layer)
  local buf = vim.api.nvim_get_current_buf()
  local active = has_cursors(buf)
  local layered = vim.b[buf].multicursor_layer

  if active and not layered then
    local set = {}
    for _, key in ipairs(layer) do
      local mode, lhs, rhs, opts = unpack(key)
      if vim.fn.maparg(lhs, mode, false, true).buffer ~= 1 then
        vim.keymap.set(mode, lhs, rhs, vim.tbl_extend('force', opts, { buffer = buf }))
        set[#set + 1] = { mode, lhs }
      end
    end
    vim.b[buf].multicursor_layer = set
  elseif not active and layered then
    for _, key in ipairs(layered) do
      vim.keymap.del(key[1], key[2], { buffer = buf })
    end
    vim.b[buf].multicursor_layer = nil
  end

  -- MCursor is global, so the current buffer's 'follow' colors the cursors of every buffer
  local group = vim.bo[buf].follow and 'MCursorFollow' or 'MCursorNoFollow'
  if vim.api.nvim_get_hl(0, { name = 'MCursor' }).link ~= group then
    vim.api.nvim_set_hl(0, 'MCursor', { link = group })
  end
end

return M
