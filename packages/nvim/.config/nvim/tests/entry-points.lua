-- Entry points (docs/architecture.md), each checked the way its caller does: lazygit's edit
-- command, Claude's Stop and SessionStart hooks, NVIM_INTEGRATION, and Rex's keys and resume rule

local t = require('tests.lib.helpers')
local rex_resume = require('core.auto-session.rex-resume')

-- This config is packages/nvim/.config/nvim, beside the lazygit, zsh, claude-code and rex packages
local packages = vim.fs.dirname(
  vim.fs.dirname(
    vim.fs.dirname(assert(vim.uv.fs_realpath(vim.env.NVIM_TEST_CONFIG)) --[[@as string]])
  )
)

local LAZYGIT_EDIT = 'lazygit/.config/lazygit/shell-functions.sh'

local REX_KEYS = 'rex/.config/rex/features/key-forwarding.lua'
local REX_NAVIGATION = 'rex/.config/rex/features/pane-navigation.lua'
local REX_RESUME = 'rex/.config/rex/features/resume-rules.lua'

-- The $CLAUDE_PID a hook runs with: the pid of its Claude
local CLAUDE_PID = '4242'

-- The files that start nvim with NVIM_INTEGRATION set
local INTEGRATION_CALLERS = {
  'git/.gitconfig',
  LAZYGIT_EDIT,
  'bin/.local/bin/shims/nvim-claude',
}

--- @param path string Relative to packages/
--- @return string
local function read(path)
  return vim.fn.readblob(vim.fs.joinpath(packages, path))
end

--- Every `--remote-expr "<expr>"` a caller's file sends
--- @param path string Relative to packages/
--- @return string[]
local function remote_exprs(path)
  local exprs = {}
  for expr in read(path):gmatch('%-%-remote%-expr "([^"]+)"') do
    exprs[#exprs + 1] = expr
  end
  t.ok(#exprs > 0, string.format('%s sends no --remote-expr', path))
  return exprs
end

--- Run cmd to its end while this nvim keeps answering the requests it sends here, and fail unless
--- it exits 0. Not SystemObj:wait(), which runs only fast events and so never answers one
--- @param cmd string[]
--- @param what string Names the command in a failure
--- @param env? table<string, string>
--- @param stdin? string
local function succeeds(cmd, what, env, stdin)
  --- @type vim.SystemCompleted?
  local result
  vim.system(cmd, { env = env, stdin = stdin, timeout = 5000 }, function(completed)
    result = completed
  end)
  local completed = t.await(function()
    return result
  end, what, 6000)
  t.eq(completed.code, 0, string.format('%s: %s', what, completed.stderr))
end

t.test("lazygit's edit command opens its files in this nvim, on the line it names", function()
  local lines = {}
  for i = 1, 20 do
    lines[i] = 'line ' .. i
  end
  -- Names that need care on the way: a quote for the expr, brackets and spaces for `:drop`
  local path = t.write("edited from lazygit's view.txt", lines)
  local other = t.write('another [one].txt', lines)
  t.cleanup(function()
    for _, file in ipairs({ path, other }) do
      -- bufadd() finds the file's buffer, or makes one when the edit never opened it
      vim.api.nvim_buf_delete(vim.fn.bufadd(file), { force = true })
    end
  end)

  --- Run an edit command as lazygit does, its functions file sourced into a shell inside this nvim
  --- @param shell string[]
  --- @param command string
  local function lazygit_runs(shell, command)
    local script = string.format('source %s\n%s', vim.fs.joinpath(packages, LAZYGIT_EDIT), command)
    succeeds(
      vim.list_extend(vim.deepcopy(shell), { script }),
      string.format('%s: %s', shell[1], command),
      { NVIM = vim.v.servername }
    )
  end

  -- lazygit quotes every path it hands over. The user's shell, and the one a plain `sh` would be
  local quoted, quoted_other = vim.fn.shellescape(path), vim.fn.shellescape(other)
  for _, shell in ipairs({ { '/bin/zsh', '-f', '-c' }, { '/bin/sh', '-c' } }) do
    vim.cmd.enew()
    lazygit_runs(shell, string.format('lazygit_edit %s %s', quoted_other, quoted))
    t.eq(vim.api.nvim_buf_get_name(0), other, shell[1] .. ': the current file of two')
    t.eq(vim.fn.buflisted(path), 1, shell[1] .. ': the second file is listed')

    lazygit_runs(shell, string.format('lazygit_edit +7 %s', quoted))
    t.eq(vim.api.nvim_buf_get_name(0), path, shell[1] .. ': the current file')
    t.eq(vim.api.nvim_win_get_cursor(0)[1], 7, shell[1] .. ': the line')
  end
end)

--- Check a Claude Code hook: every --remote-expr it sends evaluates here, and run the way Claude
--- runs it, the hook calls `module[name]` here
--- @param hook string Relative to packages/
--- @param module table
--- @param name string
--- @param payload table What Claude hands the hook on stdin
--- @return table call The arguments of the hook's call, packed with vim.F.pack_len
local function hook_call(hook, module, name, payload)
  for _, expr in ipairs(remote_exprs(hook)) do
    succeeds(
      { vim.v.progpath, '--headless', '--server', vim.v.servername, '--remote-expr', expr },
      expr
    )
  end

  local calls = t.spy(module, name, function() end)
  succeeds(
    { 'bash', vim.fs.joinpath(packages, hook) },
    hook,
    { NVIM = vim.v.servername, CLAUDE_PID = CLAUDE_PID },
    vim.json.encode(payload)
  )

  -- The hook leaves its request behind in the background
  return t.await(function()
    return calls[1]
  end, "the hook's call")
end

t.test("Claude Code's Stop hook reports its finish here", function()
  local hook = 'claude-code/.claude/hooks/nvim-when-done.sh'
  local done = require('features.ai.claudecode-nvim.done')
  -- Nothing in flight, so the done gate lets the hook run on
  local call = hook_call(hook, done, 'mark', { hook_event_name = 'Stop', background_tasks = {} })
  t.eq(call[1], CLAUDE_PID)
end)

t.test("Claude Code's SessionStart hook reports its session here", function()
  local hook = 'claude-code/.claude/hooks/nvim-session-start.sh'
  local session = require('features.ai.claudecode-nvim.session')
  -- A quote in the path needs care on the way into the expr
  local payload = {
    session_id = '2f713e74-6c61-4eb1-9a81-8b3fa75cc447',
    transcript_path = "/tmp/it's a project/2f713e74-6c61-4eb1-9a81-8b3fa75cc447.jsonl",
    hook_event_name = 'SessionStart',
    source = 'startup',
  }
  local call = hook_call(hook, session, 'report', payload)
  t.eq({ call[1], call[2], call[3] }, {
    payload.session_id,
    payload.transcript_path,
    CLAUDE_PID,
  })
end)

-- What boot_as's child prints once lualine has drawn, a tick after its refresh. It finishes its
-- startup as every test nvim does, through the file boot_as names in `startup` (t.startup_file)
local REPORT_STATUSLINE = [[
-- An aborted boot defines no UI global and has left its error on stderr: exit before nvim holds
-- that error up for a second ahead of its first screen update
if not UI then
  os.exit(0)
end
vim.api.nvim_create_autocmd('VimEnter', {
  once = true,
  callback = vim.schedule_wrap(function()
    local ok, err = pcall(function()
      dofile(startup)
      UI.statusline.refresh()
      local line
      vim.wait(2000, function()
        line = vim.api.nvim_eval_statusline(vim.o.statusline, { highlights = true })
        return line.str:find('normal', 1, true) ~= nil
      end, 10)

      local function fg_of(text)
        local at = line.str:find(text, 1, true)
        local group
        for _, highlight in ipairs(line.highlights) do
          if highlight.start < at then
            group = highlight.group
          end
        end
        return string.format('#%06x', vim.api.nvim_get_hl(0, { name = group, link = false }).fg)
      end

      local pill = require('chrome.lualine-nvim.components.mode')
      local current_mode = UI.mode.name
      local pill_fgs = {}
      for name in pairs(UI.mode.colors) do
        UI.mode.name = function()
          return name
        end
        pill_fgs[name] = pill.color().fg
      end
      UI.mode.name = current_mode

      local host = UI.integration.host
      io.stdout:write(vim.json.encode({
        text = line.str,
        host = host,
        host_fg = host and fg_of(host.label),
        normal_fg = fg_of('normal'),
        pill_fgs = pill_fgs,
        mode_colors = UI.mode.colors,
        pins_loaded = package.loaded['harpoon'] ~= nil,
      }))
    end)
    if not ok then
      io.stderr:write(err)
    end
    os.exit(0)
  end),
})
]]

--- @class tests.entry-points.Statusline
--- @field text string
--- @field host? utils.ui.integration.Host The child's own
--- @field host_fg? string The color its label is painted in, as the palette writes it
--- @field normal_fg string The color the mode's name is painted in
--- @field pill_fgs table<utils.ui.mode.Name, string> The color each mode paints the mode pill in
--- @field mode_colors table<utils.ui.mode.Name, string> The palette key each mode paints the cursor
--- line number in
--- @field pins_loaded boolean Whether the draw loaded harpoon

--- Boot a child nvim on this config the way a tool with that NVIM_INTEGRATION starts it
--- @param integration string
--- @param in_nvim_terminal? boolean Whether the tool runs in nvim's terminal, which sets $NVIM
--- @return tests.entry-points.Statusline? statusline The one it draws, nil when the boot aborts
--- @return string stderr
local function boot_as(integration, in_nvim_terminal)
  local source = string.format('local startup = %q\n', t.startup_file) .. REPORT_STATUSLINE
  local script = t.write('report-statusline.lua', vim.split(source, '\n'))
  -- vim.system hands an `env` table's job this nvim's $NVIM, unless the environment is whole
  local env = vim.fn.environ()
  env.NVIM_INTEGRATION = integration
  env.NVIM = in_nvim_terminal and vim.v.servername or nil
  local result = vim
    .system(
      { vim.v.progpath, '--headless', '-i', 'NONE', '-c', 'luafile ' .. vim.fn.fnameescape(script) },
      { env = env, clear_env = true, timeout = 30000 }
    )
    :wait()
  t.eq(result.code, 0, string.format('NVIM_INTEGRATION=%s: %s', integration, result.stderr))
  return result.stdout ~= '' and vim.json.decode(result.stdout) or nil, result.stderr
end

t.test('every NVIM_INTEGRATION a tool sets boots a statusline naming its host', function()
  local palette = UI.catppuccin.get_palette()
  local booted = {}
  for _, path in ipairs(INTEGRATION_CALLERS) do
    local sets = false
    for integration in read(path):gmatch('NVIM_INTEGRATION=([%w-]+)') do
      sets = true
      if not booted[integration] then
        booted[integration] = true
        local what = string.format('%s sets %s', path, integration)
        local statusline, stderr = boot_as(integration)
        statusline = t.ok(statusline, string.format('%s: no statusline, %s', what, stderr))
        local host = t.ok(statusline.host, what .. ': no host')
        t.ok(
          statusline.text:find(vim.pesc(host.icon) .. '%s+' .. vim.pesc(host.label)),
          string.format('%s: %q', what, statusline.text)
        )
        t.eq(statusline.host_fg, palette[host.color], what .. ": the host's color")
        t.eq(statusline.pins_loaded, false, what .. ': the draw loaded harpoon')
      end
    end
    t.ok(sets, path .. ' sets no NVIM_INTEGRATION')
  end
end)

t.test("in nvim's terminal, the mode pill turns sky in every mode", function()
  local palette = UI.catppuccin.get_palette()
  local inside = t.ok(boot_as('git', true), 'no statusline inside')
  t.eq(inside.normal_fg, palette.sky)
  for name, fg in pairs(inside.pill_fgs) do
    t.eq(fg, palette.sky, name .. ' mode inside')
  end
  t.eq(inside.mode_colors.Insert, 'green', 'the cursor line number in Insert mode inside')
  local outside = t.ok(boot_as('git'), 'no statusline outside')
  t.eq(outside.normal_fg, palette.blue)
  t.eq(outside.pill_fgs.Insert, palette.green, 'Insert mode outside')
end)

t.test('an NVIM_INTEGRATION no host answers to aborts the boot, naming the ones that do', function()
  local statusline, stderr = boot_as('no-such-tool')
  t.ok(stderr:find('Invalid NVIM_INTEGRATION "no-such-tool"', 1, true), stderr)
  t.ok(stderr:find('claude-code, git, lazygit', 1, true), stderr)
  t.eq(statusline, nil, 'a statusline is drawn')
end)

--- Whether this nvim maps `key` in any mode
--- @param key string
--- @return boolean
local function mapped(key)
  local raw = vim.keycode(key)
  for _, map in ipairs(vim.fn.maplist()) do
    if map.lhsraw == raw then
      return true
    end
  end
  return false
end

--- Run a file of the Rex config as Rex loads it, through a `rex` that records what it adds
--- @param path string Relative to packages/
--- @return { actions: table<string, table>, binds: table[], settings: table<string, any> } added
--- @return table rex The `rex` the file ran with, which its actions call when run
local function rex_load(path)
  local added = { actions = {}, binds = {}, settings = {} }
  local rex = {
    action = function(spec)
      added.actions[spec.name] = spec
    end,
    bind = function(key, action, args)
      added.binds[#added.binds + 1] = { key = key, action = action, args = args }
    end,
    set = function(name, value)
      added.settings[name] = value
    end,
  }
  local env = setmetatable({ rex = rex }, { __index = _G })
  assert(loadfile(vim.fs.joinpath(packages, path), 't', env))()
  return added, rex
end

t.test('every key the Rex config sends nvim lands on a map here', function()
  -- Rex sends an alt key to whatever runs in the pane, so only its comment says nvim reads it
  local sent = 0
  for line in vim.gsplit(read(REX_KEYS), '\n') do
    local reader = line:match('%-%- nvim: (.*)')
    if reader then
      sent = sent + 1
      local key =
        t.ok(reader:match('^<[^>]+>'), string.format('%s names no key: %s', REX_KEYS, line))
      t.ok(mapped(key), string.format('%s sends %s, which no map here takes', REX_KEYS, key))
    end
  end
  t.ok(sent > 0, REX_KEYS .. ' sends nvim no key')
end)

t.test("the Rex config's pane moves reach nvim as alt keys it maps", function()
  local added, rex = rex_load(REX_NAVIGATION)
  --- @type string?
  local written
  rex.block = {
    call = function(_, method, args)
      if method == 'process' then
        -- What Rex reports for a pane running nvim
        return { foreground = { name = 'nvim' } }
      end
      written = args.data
    end,
  }
  rex.session = {
    focus_direction = function() end,
  }

  for _, bind in ipairs(added.binds) do
    written = nil
    local action = t.ok(added.actions[bind.action], bind.key .. ' runs no action of its file')
    action.run({}, bind.args)
    -- nvim reads an escape and a letter as that letter with alt
    local letter = t.ok(
      written and written:match('^\27(%a)$'),
      string.format('%s hands nvim no alt key: %q', bind.key, tostring(written))
    )
    local key = string.format('<M-%s>', letter)
    t.ok(mapped(key), string.format('%s sends %s, which no map here takes', bind.key, key))
  end
  t.ok(#added.binds > 0, REX_NAVIGATION .. ' binds no key')
end)

t.test("the Rex config's resume rule trusts the command nvim reports", function()
  local rule = t.ok(
    rex_load(REX_RESUME).settings['resume.trust.nvim'],
    REX_RESUME .. ' sets no resume.trust.nvim'
  )

  t.set(vim.env, 'OSC7577_TOKEN', 'test-token')
  -- auto-session saves nothing in a headless nvim, unless its own tests' switch is on
  t.set(vim.env, 'AUTOSESSION_UNIT_TESTING', '1')
  local reports = t.spy(vim.api, 'nvim_ui_send', function() end)
  rex_resume.setup()
  t.cleanup(function()
    vim.api.nvim_del_augroup_by_name('core.auto-session.rex-resume')
  end)
  rex_resume.report()

  local encoded =
    t.ok(reports[1] and reports[1][1]:match(':argv=([^:]*)'), 'a report with a command')
  local argv = {}
  for element in vim.gsplit(encoded, ',') do
    argv[#argv + 1] = vim.base64.decode(element)
  end
  t.eq(argv, rule.command)
end)
