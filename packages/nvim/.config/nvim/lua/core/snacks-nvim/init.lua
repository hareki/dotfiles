-- [[ Collection of small modules: pickers, terminals, image previews and more ]]
-- Loaded here; set up per feature in `snacks-nvim` fragments (docs/conventions/split-plugins.md)

--- @module 'core.snacks-nvim.terminals'
local terminals = Defer.on_exported_call('core.snacks-nvim.terminals')
--- @module 'core.snacks-nvim.pane-title'
local pane_title = Defer.on_exported_call('core.snacks-nvim.pane-title')

return {
  UI.catppuccin.integration('snacks'),

  {
    'hareki/snacks.nvim',
    lazy = false,
    -- Set up early, as Snacks' README asks: some plugins rely on the autocmds its setup creates
    priority = Conf.priority.CORE,

    init = function()
      -- Search matches stay out of terminal windows. Set up on the first terminal, as no window has
      -- the redirect before one, which keeps core.snacks-nvim.terminals out of startup
      local group =
        vim.api.nvim_create_augroup('core.snacks-nvim.terminal-search', { clear = true })
      vim.api.nvim_create_autocmd('TermOpen', {
        group = group,
        once = true,
        callback = function(first)
          vim.api.nvim_create_autocmd({ 'BufWinEnter', 'TermOpen' }, {
            group = group,
            callback = function(event)
              for _, win in ipairs(vim.fn.win_findbuf(event.buf)) do
                terminals.sync_search_highlight(win)
              end
            end,
          })

          -- Snacks sets a terminal window's whole 'winhighlight' after BufWinEnter, and again each
          -- time it shows or updates the window; OptionSet runs in the window that changed
          vim.api.nvim_create_autocmd('OptionSet', {
            group = group,
            pattern = 'winhighlight',
            callback = function()
              terminals.sync_search_highlight(vim.api.nvim_get_current_win())
            end,
          })

          for _, win in ipairs(vim.fn.win_findbuf(first.buf)) do
            terminals.sync_search_highlight(win)
          end
        end,
      })

      -- The Rex pane takes the title of the full-screen panel up. Set up on the first terminal too,
      -- as no panel is up before one
      local title_group =
        vim.api.nvim_create_augroup('core.snacks-nvim.pane-title', { clear = true })
      vim.api.nvim_create_autocmd('TermOpen', {
        group = title_group,
        once = true,
        callback = function()
          -- Showing or hiding a panel moves focus, and closing one unfocused fires WinClosed. A
          -- panel whose app exits fires neither: Snacks closes it inside its own TermClose
          -- handler, which is not nested, so no autocmd fires from there
          vim.api.nvim_create_autocmd({ 'WinEnter', 'WinClosed', 'TermClose' }, {
            group = title_group,
            callback = function()
              -- Snacks knows a new panel's window only once opening it returns, after WinEnter, and
              -- its TermClose handler may run after this one
              vim.schedule(pane_title.sync)
            end,
          })
          vim.api.nvim_create_autocmd('VimLeavePre', {
            group = title_group,
            callback = pane_title.release,
          })

          -- The first panel entered its window before its terminal opened
          vim.schedule(pane_title.sync)
        end,
      })
    end,

    keys = {
      {
        '<A-t>',
        terminals.toggle_floating,
        mode = { 'n', 'x', 't', 'i' },
        desc = 'Toggle Floating Terminal',
      },
    },

    opts = {
      bigfile = { enabled = true },

      styles = {
        float = { zindex = Conf.zindex.FLOAT },
        terminal = vim.tbl_extend('force', UI.layout.float_fn('lg'), {
          title = ' Terminal ',
          border = 'rounded',
          zindex = Conf.zindex.PANEL,
        }),
      },
    },
  },
}
