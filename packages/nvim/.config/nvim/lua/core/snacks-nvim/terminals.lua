--- The Snacks terminals: the floating one hides once focus lands in a window around it, and the
--- full-screen panels come up one at a time, so closing one lands on the code
--- @class core.snacks-nvim.terminals
local M = {}

--- Pins a panel to Terminal mode: its app takes every key and click itself, so Normal mode there
--- only strands the cursor
--- @type snacks.win.Config
local TERMINAL_MODE = {
  keys = {
    -- Snacks' double <Esc> exit swallows the second press (Claude's rewind, Lazygit's popups), and
    -- the global <Esc><Esc> would hold each one for 'timeoutlen'; `expr` sends this rhs as keys
    term_normal = { '<Esc>', '<Esc>', mode = 't', expr = true, desc = 'Send Escape' },
  },

  --- Clicks and scrolls the app can't take, like those on the border, still leave Terminal mode
  --- @param self snacks.win
  on_buf = function(self)
    -- `show()` recreates this group right before calling `on_buf`, so nothing piles up
    vim.api.nvim_create_autocmd('TermLeave', {
      group = self.augroup,
      buf = self.buf,
      callback = function()
        -- Runs after the input that left: a click on another window has moved focus there by then
        vim.schedule(function()
          if
            vim.api.nvim_get_current_buf() == self.buf and vim.api.nvim_get_mode().mode == 'nt'
          then
            vim.cmd.startinsert()
          end
        end)
      end,
    })
  end,
}

--- Buffer variable holding a panel's Rex pane title: a buffer's, as the panel's terminal outlives
--- its window
local PANE_TITLE_VAR = 'snacks_terminal_pane_title'

--- Redirects that hide search matches in a terminal window: a group nothing defines draws as plain
--- text, while every other window still shows the matches
local SEARCH_HIDDEN_WINHL =
  'Search:TerminalSearch,CurSearch:TerminalSearch,IncSearch:TerminalSearch'

--- Hide search matches in `win` while it shows a terminal, and show them again once it doesn't
--- @param win integer
function M.sync_search_highlight(win)
  local is_terminal = vim.bo[vim.api.nvim_win_get_buf(win)].buftype == 'terminal'
  -- Setting 'winhighlight', even to its current value, redraws the whole window
  if (vim.wo[win].winhighlight:find(SEARCH_HIDDEN_WINHL, 1, true) ~= nil) == is_terminal then
    return
  end

  -- `+=` and `-=` keep the window's own redirects, like a Snacks float's
  vim.api.nvim_win_call(win, function()
    vim.cmd.setlocal(
      string.format('winhighlight%s=%s', is_terminal and '+' or '-', SEARCH_HIDDEN_WINHL)
    )
  end)
end

--- Window config of a full-screen panel: the whole editor, which hide_others detects, in Terminal
--- mode. No border or title, and the statusline covered: its app's own icon tells it runs in nvim.
--- A merge, not a Snacks style, which would lose `on_buf` to the claudecode.nvim fork's own
--- @param overrides snacks.win.Config|{} The panel's own options (position, backdrop)
--- @param pane_title? string The Rex pane's title while the panel shows (core.snacks-nvim.pane-title)
--- @return snacks.win.Config
function M.win_config(overrides, pane_title)
  return vim.tbl_extend(
    'force',
    UI.layout.full_fn(),
    { border = 'none', zindex = Conf.zindex.PANEL, b = { [PANE_TITLE_VAR] = pane_title } },
    TERMINAL_MODE,
    overrides
  )
end

--- The Rex pane's title the panel `terminal` was given, if any
--- @param terminal snacks.win
--- @return string?
function M.pane_title(terminal)
  return vim.b[terminal.buf][PANE_TITLE_VAR]
end

--- Whether `terminal` is up as a full-screen panel; `valid()` alone misses the agent's hidden float
--- @param terminal snacks.win
--- @param full utils.ui.layout.WinConfig The whole editor, to compare against
--- @return boolean
local function is_visible_panel(terminal, full)
  if not terminal:valid() then
    return false
  end

  local config = vim.api.nvim_win_get_config(terminal.win)
  if config.relative == '' or config.hide then
    return false
  end

  return config.width >= full.width and config.height >= full.height
end

--- The full-screen panel that is up, every other window then being under it
--- @return snacks.win?
function M.visible()
  local full = UI.layout.full()
  for _, terminal in ipairs(Snacks.terminal.list()) do
    if is_visible_panel(terminal, full) then
      return terminal
    end
  end
end

--- Run `callback` whenever focus returns to the panel up now, deferred like UI.float.on_focus_loss.
--- For a float over that panel this is its focus loss; a panel opened later only covers the float
--- @param group integer Augroup that lives as long as the float listens
--- @param callback fun()
--- @return nil
local function on_focus_return(group, callback)
  local panel = M.visible()
  if not panel then
    return
  end

  vim.api.nvim_create_autocmd('WinEnter', {
    group = group,
    callback = function()
      vim.schedule(function()
        if panel.win == vim.api.nvim_get_current_win() then
          callback()
        end
      end)
    end,
  })
end

--- Hide every visible full-screen panel except the one owning `buf`. Call it right before
--- toggling a panel: a no-op when that panel is already up, since nothing else can be.
--- @param buf? integer Buffer of the panel about to be toggled; nil when it doesn't exist yet
function M.hide_others(buf)
  local full = UI.layout.full()
  for _, terminal in ipairs(Snacks.terminal.list()) do
    if terminal.buf ~= buf and is_visible_panel(terminal, full) then
      terminal:hide()
    end
  end
end

--- @param self snacks.win
local function hide_on_focus_loss(self)
  local function hide()
    if self:valid() then
      self:hide()
    end
  end

  -- `show()` recreates this group before calling `on_win`, so nothing piles up
  UI.float.on_focus_loss(self.augroup, hide)
  -- Opened over a full-screen panel, the window around it is that panel
  on_focus_return(self.augroup, hide)
end

--- @return nil
function M.toggle_floating()
  Snacks.terminal.toggle(nil, { win = { position = 'float', on_win = hide_on_focus_loss } })
end

return M
