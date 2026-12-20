--- What a test file uses, run by tests/lib/boot.lua after the full boot (VeryLazy too). What a test
--- acquires here (spies, buffers, tabs, floats, pickers) is undone when it ends, pass or fail
--- @class tests.lib.helpers
local M = {}

--- The real vim.lsp.start, which boot.lua replaces with a stub returning nil
--- @type fun(config: vim.lsp.ClientConfig, opts?: table): integer?
M.lsp_start = vim.lsp.start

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
    -- Blames the caller of wait_for() or await()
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

--- Write a file under the boot's cwd (see write()) and edit it, detecting its filetype
--- @param name string
--- @param lines string[]
--- @return integer buf
function M.file(name, lines)
  local path = M.write(name, lines)
  vim.cmd.edit(vim.fn.fnameescape(path))
  local buf = vim.api.nvim_get_current_buf()
  wipe_after(buf)
  return buf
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
--- @return integer buf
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
  return win, buf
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

--- A child nvim on this config, booted the way the tests' own is (VeryLazy fired), for what only
--- its main loop does (Terminal mode, the keys cursors replay). It exits when the test ends
--- @return integer chan Its RPC channel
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

  vim.rpcrequest(
    chan,
    'nvim_exec_lua',
    [[vim.api.nvim_exec_autocmds('User', { pattern = 'VeryLazy', modeline = false })]],
    {}
  )
  return chan
end

--- @class tests.lib.helpers.Agent
--- @field started fun(nth: integer): { pid: string, nvim: string, args: string[] } The stand-in's `nth` start in the test, once it has started: the pid its hooks report ($CLAUDE_PID), the $NVIM they reach nvim by, and the arguments
--- @field quit fun() Quit the pane's Claude, and wait for Rex to close its pane
--- @field leave fun() Zoom nvim's pane over the agent's, as cmd+a in the agent's pane does (rex's `features/coding-agent.lua`)
--- @field rex fun(args: string[], input?: string): table Ask the test's Rex server, for its JSON
--- @field editor string The block standing in for nvim's own

--- A stand-in Claude for the agent pane until the test ends, on a Rex server of the test's own.
--- nvim's block there is a pane running `cat`, and a `claude` first on the PATH records each start
--- and runs until a line is typed in it, as `/exit` ends Claude. <A-a> starts it in a pane beside
--- that block, loading claudecode.nvim on the first press. The pane's Claude and the server are
--- stopped when the test ends
--- @return tests.lib.helpers.Agent
function M.claude()
  local pane = require('features.ai.claudecode-nvim.pane')
  local bin = vim.fs.joinpath(vim.uv.cwd(), 'claude-bin')
  local log = vim.fs.joinpath(vim.uv.cwd(), 'claude-starts')
  if not vim.uv.fs_stat(bin) then
    vim.fn.mkdir(bin, 'p')
    vim.fn.writefile({
      '#!/bin/sh',
      string.format('printf "%%s\\t%%s\\t%%s\\n" "$$" "$NVIM" "$*" >> %s', vim.fn.shellescape(log)),
      'read -r _',
    }, vim.fs.joinpath(bin, 'claude'))
    vim.fn.setfperm(vim.fs.joinpath(bin, 'claude'), 'rwxr-xr-x')
  end

  -- Under /tmp: a socket path holds about a hundred characters, and $TMPDIR takes half of them
  local dir = assert(vim.uv.fs_mkdtemp('/tmp/nvim-tests-rex.XXXXXX'))
  local server = string.format('unix://%s/rex.sock', dir)
  vim.fn.mkdir(vim.fs.joinpath(dir, 'home'))
  -- Its panes start from its environment: a scratch one, where no shell startup file of the
  -- user's runs. No config and no saved sessions, so it holds only the panes the test starts
  local daemon = vim.system({
    vim.fn.exepath('rex'),
    'server',
    'run',
    '--listen',
    server,
    '--state-dir',
    vim.fs.joinpath(dir, 'state'),
    '--restore=false',
    '--config',
    '/dev/null',
  }, {
    clear_env = true,
    env = {
      HOME = vim.fs.joinpath(dir, 'home'),
      USER = vim.env.USER,
      LOGNAME = vim.env.USER,
      SHELL = '/bin/zsh',
      LANG = 'en_US.UTF-8',
      PATH = '/usr/bin:/bin:/usr/sbin:/sbin',
      TMPDIR = dir .. '/',
    },
  })
  M.cleanup(function()
    daemon:kill('sigterm')
    daemon:wait(2000)
    vim.fn.delete(dir, 'rf')
    vim.fn.delete(log)
  end)
  M.wait_for(function()
    return vim.uv.fs_stat(vim.fs.joinpath(dir, 'rex.sock')) ~= nil
  end, 'the Rex server to listen', 5000)

  local function rex(args, input)
    local command = vim.list_extend({ 'rex', '--autostart=false', '-S', server }, args)
    local result = vim.system(command, { text = true, stdin = input }):wait(5000)
    M.eq(result.code, 0, string.format('rex %s: %s', table.concat(args, ' '), result.stderr))
    return result.stdout ~= '' and vim.json.decode(result.stdout) or {}
  end

  local created = rex({ 'new', 'nvim', '--json', '--shell=none', '--', '/bin/cat' })
  local editor = created.initial_windows[1].block_ids[1]

  M.set(vim.env, 'PATH', bin .. ':' .. vim.env.PATH)
  -- What a pane of that server would give nvim: the plugin and the config ask Rex through them
  M.set(vim.env, 'REX_SERVER', server)
  M.set(vim.env, 'REX_BLOCK', editor)
  M.set(vim.env, 'REX_SESSION', nil)
  -- The last one registered, so the server still answers the close
  M.cleanup(function()
    if pane.block() then
      vim.cmd.ClaudeCodeClose()
    end
  end)

  --- @type tests.lib.helpers.Agent
  return {
    rex = rex,
    editor = editor,
    started = function(nth)
      local line = M.await(function()
        local lines = vim.uv.fs_stat(log) and vim.fn.readfile(log) or {}
        return lines[nth]
      end, string.format('start %d of the stand-in claude', nth))
      local pid, nvim, args = unpack(vim.split(line, '\t'))
      return { pid = pid, nvim = nvim, args = vim.split(args, ' ', { trimempty = true }) }
    end,
    quit = function()
      local block = M.ok(pane.block(), 'no agent pane to quit')
      -- The stand-in reads the line and exits, and Rex closes the pane of a program that ended
      rex({ 'send', '-b', block }, '\r')
      M.wait_for(function()
        return not pane.running()
      end, 'Rex to close the agent pane')
      -- claudecode.nvim goes by what it last knew of the pane until the event loop turns, and a
      -- press right after this would still be in that turn
      vim.wait(1)
    end,
    leave = function()
      local zoom = vim.json.encode({ block_id = editor, zoom = true })
      rex({ 'api', 'call', '-s', editor, 'session.zoom_block', zoom })
    end,
  }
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
