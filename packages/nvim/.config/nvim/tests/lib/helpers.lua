--- What a test file uses, run by tests/lib/boot.lua after the full boot (VeryLazy too). What a test
--- acquires here (spies, buffers, tabs, floats, pickers) is undone when it ends, pass or fail
--- @class tests.lib.helpers
local M = {}

--- The real vim.lsp.start, which tests/lib/startup.lua replaces with a stub returning nil
--- @type fun(config: vim.lsp.ClientConfig, opts?: table): integer?
M.lsp_start = vim.lsp.start

--- The path of tests/lib/startup.lua, which finishes the startup of every nvim a test runs in:
--- dofile() it there once VimEnter has passed
--- @type string
M.startup_file = vim.fs.joinpath(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)), 'startup.lua')

--- Modules loaded by VimEnter, before VeryLazy: the startup path
--- @type string[]
M.startup_modules = {}

--- @type { name: string, fn: fun() }[]
local tests = {}

--- What the running test undoes when it ends, in the order registered
--- @type fun()[]
local cleanups = {}

--- Register a test; tests run in order in one nvim process
--- @param name string
--- @param fn fun()
function M.test(name, fn)
  tests[#tests + 1] = { name = name, fn = fn }
end

--- Run `fn` when the running test ends, pass or fail, after the cleanups registered later than it.
--- For what the helpers below cannot undo: a module's own state, a window, an augroup
--- @param fn fun()
function M.cleanup(fn)
  cleanups[#cleanups + 1] = fn
end

--- Set tbl[key] until the test ends: a module in package.loaded, an environment variable, a field
--- @param tbl table
--- @param key any
--- @param value any
function M.set(tbl, key, value)
  local original = tbl[key]
  tbl[key] = value
  M.cleanup(function()
    tbl[key] = original
  end)
end

--- @param actual any
--- @param expected any
--- @param msg? string
function M.eq(actual, expected, msg)
  if not vim.deep_equal(actual, expected) then
    error(
      string.format(
        '%sexpected %s, got %s',
        msg and (msg .. ': ') or '',
        vim.inspect(expected),
        vim.inspect(actual)
      ),
      2
    )
  end
end

--- @generic T
--- @param value T?
--- @param msg? string
--- @return T value
function M.ok(value, msg)
  if not value then
    error(msg or 'expected a truthy value', 2)
  end
  return value
end

--- @param predicate fun(): boolean
--- @param msg string
--- @param timeout_ms? integer
local function wait(predicate, msg, timeout_ms)
  if not vim.wait(timeout_ms or 2000, predicate, 10) then
    -- Blames the caller of wait_for(), wait_count() or await()
    error('timed out waiting for ' .. msg, 3)
  end
end

--- Run the event loop (timers, scheduled callbacks, RPC replies) until predicate holds
--- @param predicate fun(): boolean
--- @param msg string What is awaited, for the failure
--- @param timeout_ms? integer Default 2000
function M.wait_for(predicate, msg, timeout_ms)
  wait(predicate, msg, timeout_ms)
end

--- Run the event loop until `list` holds `count` entries
--- @param list any[]
--- @param count integer
--- @param msg string What is awaited, for the failure
function M.wait_count(list, count, msg)
  wait(function()
    return #list == count
  end, msg)
end

--- Run the event loop until `get` returns a value, and return it
--- @generic T
--- @param get fun(): T?
--- @param msg string What is awaited, for the failure
--- @param timeout_ms? integer Default 2000
--- @return T value
function M.await(get, msg, timeout_ms)
  local value
  wait(function()
    value = get()
    return value ~= nil
  end, msg, timeout_ms)
  return value
end

--- Run the event loop for a while, letting pending callbacks fire
--- @param ms? integer Default 50
function M.settle(ms)
  vim.wait(ms or 50)
end

--- Record every call of tbl[key] until the test ends, calling through unless `fake` replaces it
--- @param tbl table
--- @param key string
--- @param fake? function
--- @return table[] calls Each call's arguments, packed with vim.F.pack_len
function M.spy(tbl, key, fake)
  local original = tbl[key]
  local calls = {}
  M.set(tbl, key, function(...)
    calls[#calls + 1] = vim.F.pack_len(...)
    return (fake or original)(...)
  end)
  return calls
end

--- Hand each vim.system call of the program `name` to `fake` until the test ends; others run
--- @param name string
--- @param fake fun(cmd: string[], opts?: vim.SystemOpts, on_exit: fun(out: vim.SystemCompleted))
function M.fake_system(name, fake)
  local system = vim.system
  M.set(vim, 'system', function(cmd, opts, on_exit)
    if cmd[1] ~= name then
      return system(cmd, opts, on_exit)
    end
    return fake(cmd, opts, on_exit)
  end)
end

--- Record the notices sent through vim.notify until the test ends, showing none
--- @return { level: integer, title?: string, msg: string }[] notices
function M.notices()
  local notices = {}
  M.spy(vim, 'notify', function(msg, level, opts)
    notices[#notices + 1] = { level = level, title = opts and opts.title, msg = msg }
  end)
  return notices
end

--- The statusline's text after a forced redraw: lualine's own runs on a 1 s timer
--- @return string
function M.statusline()
  UI.statusline.refresh()
  return vim.api.nvim_eval_statusline(vim.o.statusline, {}).str
end

--- Wipe `buf` when the test ends, unless the test already did
--- @param buf integer
local function wipe_after(buf)
  M.cleanup(function()
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end)
end

--- Open a listed scratch buffer in the current window, so FileType handlers run as for a file
--- @param filetype? string
--- @param lines? string[]
--- @return integer buf
function M.buffer(filetype, lines)
  local buf = vim.api.nvim_create_buf(true, false)
  wipe_after(buf)
  vim.api.nvim_set_current_buf(buf)
  if lines then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  end
  if filetype then
    vim.bo[buf].filetype = filetype
  end
  return buf
end

--- Write a file under the boot's cwd (a private temp dir), making its directories
--- @param name string
--- @param lines string[]
--- @return string path
function M.write(name, lines)
  local path = vim.fs.joinpath(vim.uv.cwd(), name)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  vim.fn.writefile(lines, path)
  return path
end

--- Edit the file at `path`, detecting its filetype, its buffer wiped when the test ends
--- @param path string Absolute, or relative to the boot's cwd
--- @return integer buf
function M.edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
  local buf = vim.api.nvim_get_current_buf()
  wipe_after(buf)
  return buf
end

--- Write a file under the boot's cwd (see write()) and edit it (see edit())
--- @param name string
--- @param lines string[]
--- @return integer buf
function M.file(name, lines)
  return M.edit(M.write(name, lines))
end

--- Open a new tab, closed with its windows when the test ends
--- @return integer tabpage
function M.tab()
  vim.cmd.tabnew()
  local tabpage = vim.api.nvim_get_current_tabpage()
  M.cleanup(function()
    if vim.api.nvim_tabpage_is_valid(tabpage) then
      vim.cmd(string.format('tabclose! %d', vim.api.nvim_tabpage_get_number(tabpage)))
    end
  end)
  return tabpage
end

--- Open a small float on a scratch buffer over the editor, gone with its buffer when the test ends
--- @param enter? boolean Focus it; by default the current window stays current
--- @return integer win
function M.float(enter)
  local buf = vim.api.nvim_create_buf(false, true)
  wipe_after(buf)
  local win = vim.api.nvim_open_win(buf, enter == true, {
    relative = 'editor',
    row = 1,
    col = 1,
    width = 10,
    height = 1,
  })
  return win
end

--- The map on lhs: `buf`'s own when given, else the global one
--- @param mode string
--- @param lhs string In any notation keycode() reads (`<leader>F`, `<Tab>`)
--- @param buf? integer
--- @return table? map A dict from nvim_get_keymap() or nvim_buf_get_keymap(), nil when unmapped
function M.keymap(mode, lhs, buf)
  -- Compared as keytrans() text: lhsraw keeps keys like <C-S> unsimplified
  local wanted = vim.fn.keytrans(vim.keycode(lhs))
  local maps = buf and vim.api.nvim_buf_get_keymap(buf, mode) or vim.api.nvim_get_keymap(mode)
  for _, map in ipairs(maps) do
    if vim.fn.keytrans(map.lhsraw) == wanted then
      return map
    end
  end
end

--- The callback of the map on lhs (see keymap()), failing the test when there is none
--- @param mode string
--- @param lhs string
--- @param buf? integer
--- @return function
function M.map_callback(mode, lhs, buf)
  local where = buf and string.format('buffer %d', buf) or 'the global maps'
  local map =
    M.ok(M.keymap(mode, lhs, buf), string.format('no %s map on %s in %s', mode, lhs, where))
  return M.ok(map.callback, string.format('%s maps no callback', lhs))
end

--- Type `keys` as the user would, mappings applied, and run them before returning
--- Needed for a key lazy.nvim's stub holds: a map callback call leaves the key it replays unread
--- @param keys string In map notation, such as `<leader>e`
--- @return nil
function M.press(keys)
  vim.api.nvim_feedkeys(vim.keycode(keys), 'mx', false)
end

--- @class tests.lib.helpers.Child
--- @field lua fun(code: string, ...): any Runs code in it, after what it has queued, with `...` as its arguments, and returns its result
--- @field input fun(keys: string) Types keys into it, in map notation (`<leader>` too)

--- A child nvim on this config, booted the way the tests' own is (tests/lib/startup.lua), for what
--- only its main loop does (Terminal mode, the keys cursors replay). It exits when the test ends
--- @return tests.lib.helpers.Child
function M.child()
  local chan = vim.fn.jobstart(
    { vim.v.progpath, '--embed', '--headless', '-i', 'NONE' },
    { rpc = true }
  )
  M.ok(chan > 0, 'the child nvim starts')
  M.cleanup(function()
    -- os.exit, as every boot here ends: no session save
    vim.rpcnotify(chan, 'nvim_exec_lua', 'os.exit(0)', {})
    vim.fn.jobwait({ chan }, 3000)
  end)

  vim.rpcrequest(chan, 'nvim_exec_lua', 'dofile(...)', { M.startup_file })

  --- @type tests.lib.helpers.Child
  return {
    lua = function(code, ...)
      return vim.rpcrequest(chan, 'nvim_exec_lua', code, { ... })
    end,
    input = function(keys)
      vim.rpcrequest(chan, 'nvim_input', (keys:gsub('<leader>', vim.g.mapleader)))
    end,
  }
end

--- End the stand-in app in panel terminal `buf` by typing its exit line, and wait for the panel to
--- close. Snacks keeps a panel up on a failed exit, and a wipe with input pending hangs vim.wait
--- @param buf integer
local function exit_app(buf)
  vim.api.nvim_chan_send(vim.bo[buf].channel, '\r')
  M.wait_for(function()
    return not vim.api.nvim_buf_is_valid(buf)
  end, 'the panel to close')
end

--- A stand-in Claude for the agent panel until the test ends: a `claude` first on the PATH that
--- records each start and runs until a line is typed in it, as `/exit` ends Claude
--- @return fun(nth: integer): { pid: string, args: string[] } started Its `nth` start in the test,
--- once it has started: the pid its hooks report ($CLAUDE_PID) and the arguments
--- @return fun() quit Quit the panel's Claude, and wait for claudecode.nvim to close the panel
function M.claude()
  local panel = require('features.ai.claudecode-nvim.panel')
  local bin = vim.fs.joinpath(vim.uv.cwd(), 'claude-bin')
  local log = vim.fs.joinpath(vim.uv.cwd(), 'claude-starts')
  if not vim.uv.fs_stat(bin) then
    local stand_in = M.write('claude-bin/claude', {
      '#!/bin/sh',
      string.format('printf "%%s %%s\\n" "$$" "$*" >> %s', vim.fn.shellescape(log)),
      'read -r _',
    })
    vim.fn.setfperm(stand_in, 'rwxr-xr-x')
  end

  M.set(vim.env, 'PATH', bin .. ':' .. vim.env.PATH)
  M.cleanup(function()
    if panel.buf() then
      vim.cmd.ClaudeCodeClose()
    end
    vim.fn.delete(log)
  end)

  local function started(nth)
    local line = M.await(function()
      local lines = vim.uv.fs_stat(log) and vim.fn.readfile(log) or {}
      return lines[nth]
    end, string.format('start %d of the stand-in claude', nth))
    local fields = vim.split(line, ' ', { trimempty = true })
    return { pid = table.remove(fields, 1), args = fields }
  end

  local function quit()
    exit_app(M.ok(panel.buf(), 'no agent panel to quit'))
  end

  return started, quit
end

--- A stand-in Lazygit until the test ends: a `lazygit` first on the PATH that records the arguments
--- it starts with and runs until the test ends, when its terminal closes
--- @return fun(): snacks.win? terminal The terminal running it, while one is
--- @return fun(): string[] started_with The arguments it started with, once it has
function M.lazygit()
  local bin = vim.fs.joinpath(vim.uv.cwd(), 'lazygit-bin')
  local stand_in = vim.fs.joinpath(bin, 'lazygit')
  -- One argument per line, renamed into place so that a read never finds half of them
  local log = vim.fs.joinpath(vim.uv.cwd(), 'lazygit-args')
  if not vim.uv.fs_stat(stand_in) then
    M.write('lazygit-bin/lazygit', {
      '#!/bin/sh',
      string.format('printf "%%s\\n" "$@" > %s', vim.fn.shellescape(log .. '.tmp')),
      string.format('mv %s %s', vim.fn.shellescape(log .. '.tmp'), vim.fn.shellescape(log)),
      'exec sleep 1000',
    })
    vim.fn.setfperm(stand_in, 'rwxr-xr-x')
  end

  local function terminal()
    for _, candidate in ipairs(Snacks.terminal.list()) do
      -- Nvim names it term://{cwd}//{pid}:{cmd}, the command resolved on the PATH
      if vim.endswith(vim.api.nvim_buf_get_name(candidate.buf), ':' .. stand_in) then
        return candidate
      end
    end
  end

  local function started_with()
    return M.await(function()
      return vim.uv.fs_stat(log) and vim.fn.readfile(log) or nil
    end, 'the stand-in lazygit to start')
  end

  M.set(vim.env, 'PATH', bin .. ':' .. vim.env.PATH)
  M.cleanup(function()
    local running = terminal()
    if running then
      -- A start still under way would leave its arguments to the next test
      started_with()
      running:close()
    end
    vim.fn.delete(log)
  end)

  return terminal, started_with
end

--- Plain panels opened so far: Snacks keys terminals on command and count, so each takes the next
local panel_count = 0

--- A plain full-screen panel until the test ends, a new one on each call: a terminal whose app runs
--- until a line is typed in it, in the window config every panel builds on
--- @param pane_title? string The Rex pane's title while it shows (core.snacks-nvim.pane-title)
--- @return snacks.win panel
--- @return fun() exit End its app, as quitting Lazygit does, and wait for Snacks to close the panel
function M.panel(pane_title)
  local terminals = require('core.snacks-nvim.terminals')
  panel_count = panel_count + 1
  local panel = Snacks.terminal.open(
    { 'sh', '-c', 'read -r _' },
    { count = panel_count, win = terminals.win_config({}, pane_title) }
  )
  local buf = M.ok(panel.buf, 'no plain panel buffer')
  M.cleanup(function()
    panel:close()
  end)

  return panel, function()
    exit_app(buf)
  end
end

--- Close a Snacks picker and wait for the teardown snacks schedules
--- @param picker snacks.Picker
function M.close_picker(picker)
  picker:close()
  M.wait_for(function()
    return picker.preview == nil
  end, 'the picker teardown')
end

--- The open picker of `source`, once it shows and `ready` holds; closed when the test ends
--- @param source string
--- @param ready? fun(picker: snacks.Picker): boolean Default: it lists an item
--- @param msg? string What is awaited, for the failure
--- @return snacks.Picker
function M.await_picker(source, ready, msg)
  ready = ready or function(picker)
    return #picker:items() > 0
  end

  local picker = M.await(function()
    local candidate = Snacks.picker.get({ source = source })[1]
    if candidate and candidate.shown and ready(candidate) then
      return candidate
    end
  end, msg or string.format('the %s picker to list its items', source))
  M.cleanup(function()
    if not picker.closed then
      M.close_picker(picker)
    end
  end)
  return picker
end

--- Run `open`, then wait for the picker of `source` it opens (see await_picker())
--- @param open fun()
--- @param source string
--- @param ready? fun(picker: snacks.Picker): boolean
--- @param msg? string
--- @return snacks.Picker
function M.open_picker(open, source, ready, msg)
  open()
  return M.await_picker(source, ready, msg)
end

--- Run auto-session's Rex reporter as a boot under a Rex pane would, recording what it sends the UI
--- @param token string
--- @return table[] calls Each nvim_ui_send call's arguments
function M.rex_resume(token)
  M.set(vim.env, 'OSC7577_TOKEN', token)
  -- auto-session saves nothing in a headless nvim, unless its own tests' switch is on
  M.set(vim.env, 'AUTOSESSION_UNIT_TESTING', '1')
  local calls = M.spy(vim.api, 'nvim_ui_send', function() end)
  require('core.auto-session.rex-resume').setup()
  M.cleanup(function()
    vim.api.nvim_del_augroup_by_name('core.auto-session.rex-resume')
  end)
  return calls
end

--- @return integer? win The open Trouble list
local function trouble_win()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == 'trouble' then
      return win
    end
  end
end

--- The open Trouble list, once it shows; closed when the test ends
--- @return integer win
function M.await_trouble()
  M.cleanup(function()
    local trouble = require('trouble')
    trouble.close()
    M.wait_for(function()
      return trouble_win() == nil
    end, 'the Trouble list to close')
  end)

  -- Not M.await(trouble_win): LuaLS would bind T to its `integer?` return, nil included
  return M.await(function()
    return trouble_win()
  end, 'the Trouble list to open')
end

--- Focus `win`, a Trouble list, with the cursor on its first row showing `text`, once one does
--- @param win integer
--- @param text string
function M.focus_trouble_row(win, text)
  local lnum = M.await(function()
    local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
    for row, line in ipairs(lines) do
      if line:find(text, 1, true) then
        return row
      end
    end
  end, string.format('a Trouble row showing %q', text))
  vim.api.nvim_set_current_win(win)
  vim.api.nvim_win_set_cursor(win, { lnum, 0 })
end

--- Hold each terminal a test opens until it runs its app. Closing one sooner ends this nvim with a
--- SIGHUP: the child forked for the app still has Neovim's signal handlers, writing to a shared pipe
--- TODO: drop once Neovim blocks signals while it forks a terminal's child (pty_proc_unix.c)
local function await_terminal_apps()
  vim.api.nvim_create_autocmd('TermOpen', {
    callback = function(event)
      -- None for a terminal with no process (nvim_open_term)
      local pid = vim.b[event.buf].terminal_job_pid
      -- Fast events only: a test may count on what is scheduled not having run yet
      vim.wait(2000, function()
        local proc = pid and vim.api.nvim_get_proc(pid)
        return not proc or proc.name ~= 'nvim'
      end, 10, true)
    end,
  })
end

--- Run the cleanups the test that just ended registered, newest first, each one whatever the
--- others did; one may register more (a module reset that opens a window)
--- @return string[] errors
local function unwind()
  local errors = {}
  while #cleanups > 0 do
    local ok, err = xpcall(table.remove(cleanups), debug.traceback)
    if not ok then
      errors[#errors + 1] = 'cleanup: ' .. err
    end
  end
  return errors
end

--- Run the registered tests, reporting each through `out`; called by boot.lua
--- @param out fun(text: string)
--- @return integer failed
function M._run(out)
  local file = vim.fn.fnamemodify(vim.env.NVIM_TEST_PAYLOAD, ':t:r')
  local failed = 0
  await_terminal_apps()
  for _, test in ipairs(tests) do
    local ok, err = xpcall(test.fn, debug.traceback)
    local errors = unwind()
    if not ok then
      table.insert(errors, 1, err)
    end

    if #errors == 0 then
      out(string.format('ok    %s: %s\n', file, test.name))
    else
      failed = failed + 1
      out(string.format('FAIL  %s: %s\n%s\n', file, test.name, table.concat(errors, '\n')))
    end
  end
  return failed
end

return M
