-- Neovim's own cursors on multicursor.nvim's keys. Cursors replay only what the user types, which
-- a test here cannot, so a child nvim on this config takes the keys over RPC

local t = require('tests.lib.helpers')

--- @class tests.multicursor.State
--- @field lines string[]
--- @field cursors string[] Each cursor's "row:col", (0,0)-indexed
--- @field main string The main cursor's "row:col", (0,0)-indexed
--- @field mode string
--- @field follow boolean
--- @field color string? The group MCursor links to
--- @field layer string? The desc of the buffer's own normal <Esc>

-- Waits first, so the CmdAtom autocmds the keys queued have run
local STATE = [[
  vim.wait(20)
  local ns = vim.api.nvim_create_namespace('nvim.multicursor')
  local function pos(row, col)
    return string.format('%d:%d', row, col)
  end
  local marks = vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {})
  local cursor = vim.api.nvim_win_get_cursor(0)
  local esc = vim.fn.maparg('<Esc>', 'n', false, true)
  return {
    lines = vim.api.nvim_buf_get_lines(0, 0, -1, false),
    cursors = vim.tbl_map(function(mark)
      return pos(mark[2], mark[3])
    end, marks),
    main = pos(cursor[1] - 1, cursor[2]),
    mode = vim.api.nvim_get_mode().mode,
    follow = vim.bo.follow,
    color = vim.api.nvim_get_hl(0, { name = 'MCursor' }).link,
    layer = esc.buffer == 1 and esc.desc or nil,
  }
]]

--- A child nvim on this config (VeryLazy fired) editing `lines`, the main cursor at their start
--- @param lines string[]
--- @return fun(keys: string): tests.multicursor.State keys Types keys into it, then reports on it
local function child(lines)
  local chan = vim.fn.jobstart(
    { vim.v.progpath, '--embed', '--headless', '-i', 'NONE' },
    { rpc = true }
  )
  t.ok(chan > 0, 'the child nvim starts')
  t.cleanup(function()
    -- os.exit, as every boot here ends: no session save
    vim.rpcnotify(chan, 'nvim_exec_lua', 'os.exit(0)', {})
    vim.fn.jobwait({ chan }, 3000)
  end)

  vim.rpcrequest(
    chan,
    'nvim_exec_lua',
    [[
      vim.api.nvim_exec_autocmds('User', { pattern = 'VeryLazy', modeline = false })
      vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(true, false))
      vim.api.nvim_buf_set_lines(0, 0, -1, false, ...)
    ]],
    { lines }
  )

  return function(keys)
    vim.rpcrequest(chan, 'nvim_input', (keys:gsub('<leader>', vim.g.mapleader)))
    return vim.rpcrequest(chan, 'nvim_exec_lua', STATE, {})
  end
end

t.test('<C-n> leaves a cursor on each match it moves from, and edits replay at them', function()
  local keys = child({ 'foo bar foo', 'xx foo yy', 'foo' })

  local state = keys('l<C-n><C-n>')
  t.eq(state.cursors, { '0:0', '0:8' }, 'the cursors, the first at the start of its word')
  t.eq(state.main, '1:3', 'the main cursor')
  t.eq(state.follow, true, "the first cursor turns 'follow' on")
  t.eq(state.color, 'MCursorFollow', 'the cursor color')
  t.eq(state.layer, 'Multicursor: Enable Follow or Clear Cursors', 'the layer <Esc>')

  t.eq(keys('ciwZ<Esc>').lines, { 'Z bar Z', 'xx Z yy', 'foo' }, 'the lines after the edit')

  state = keys('<Esc>')
  t.eq(state.cursors, {}, 'the cursors after <Esc>')
  t.eq(state.layer, nil, 'the layer <Esc> after the cursors are gone')
end)

t.test("the skip keys move the main cursor alone, though 'follow' is on", function()
  local keys = child({ 'foo', 'foo', 'foo', 'foo', 'foo', 'foo' })

  local state = keys('<C-n><C-S-n>')
  t.eq(state.cursors, { '0:0' }, 'the cursors after a match skip')
  t.eq(state.main, '2:0', 'the main cursor after a match skip')

  state = keys('<C-Down><C-Right>')
  t.eq(state.cursors, { '0:0', '2:0' }, 'the cursors after a line skip')
  t.eq(state.main, '4:0', 'the main cursor after a line skip')
end)

t.test('<C-n> on a selection has every cursor select its own match', function()
  local keys = child({ 'foo.bar x foo.bar', 'foo.bar' })

  local state = keys('v6l<C-n><C-n>')
  t.eq(state.mode, 'v', 'the main cursor selects its match')
  t.eq(state.cursors, { '0:0', '0:10' }, 'the cursors')

  t.eq(keys('cZ<Esc>').lines, { 'Z x Z', 'Z' }, 'the lines after changing the selections')
end)

t.test('<C-n> takes a count, and leaves no cursor where nothing else matches', function()
  local state = child({ 'foo foo foo foo' })('3<C-n>')
  t.eq(state.cursors, { '0:0', '0:4', '0:8' }, 'the cursors after 3<C-n>')
  t.eq(state.main, '0:12', 'the main cursor after 3<C-n>')

  state = child({ 'foo bar' })('<C-n>')
  t.eq(state.cursors, {}, 'the cursors on a lone word')
  t.eq(state.layer, nil, 'the layer <Esc> on a lone word')
end)

t.test('<C-n> on a line selection matches whole lines and keeps them linewise', function()
  local keys = child({ 'foo', 'x', 'foobar', 'foo' })

  local state = keys('V<C-n>')
  t.eq(state.mode, 'V', 'the main cursor selects its match')
  t.eq(state.main, '3:2', 'the main cursor, past the line foo only starts')

  t.eq(keys('d').lines, { 'x', 'foobar' }, 'the lines after deleting the selections')
end)

t.test("<F37> toggles a cursor with 'follow' off, which the layer <Esc> turns on first", function()
  local keys = child({ 'one two' })

  local state = keys('<F37>w')
  t.eq(state.cursors, { '0:0' }, 'the toggled cursor')
  t.eq(state.follow, false, "'follow' after a toggle")
  t.eq(state.color, 'MCursorNoFollow', 'the cursor color')

  state = keys('<Esc>')
  t.eq(state.follow, true, "'follow' after the first <Esc>")
  t.eq(state.color, 'MCursorFollow', 'the cursor color')
  t.eq(state.cursors, { '0:0' }, 'the cursors after the first <Esc>')

  t.eq(keys('<Esc>').cursors, {}, 'the cursors after the second <Esc>')
end)

t.test("<leader>mx drops the main cursor, which takes the next cursor's place", function()
  local keys = child({ 'foo foo foo' })
  keys('<C-n><C-n>')

  local state = keys('<leader>mx')
  t.eq(state.cursors, { '0:4' }, 'the cursors left')
  t.eq(state.main, '0:0', 'the main cursor')
end)

t.test('<leader>mx on a cursor, where ]C leaves the main one, drops that cursor', function()
  local keys = child({ 'foo foo foo' })
  keys('<F37>w<F37>w]C')

  local state = keys('<leader>mx')
  t.eq(state.cursors, {}, 'the cursors left')
  t.eq(state.main, '0:4', 'the main cursor')
end)
