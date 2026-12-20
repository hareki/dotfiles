-- UI.winhighlight: putting a set of 'winhighlight' redirects on a window and taking it off, for
-- the conflict highlights and the search matches hidden in terminal windows

local t = require('tests.lib.helpers')

local REDIRECTS = 'Search:Comment,CurSearch:Comment'

--- Count the sets of 'winhighlight' in `win` until the test ends
--- @param win integer
--- @return fun(): integer count
local function count_sets(win)
  local count = 0
  local autocmd = vim.api.nvim_create_autocmd('OptionSet', {
    pattern = 'winhighlight',
    callback = function()
      -- OptionSet runs in the window that changed
      if vim.api.nvim_get_current_win() == win then
        count = count + 1
      end
    end,
  })
  t.cleanup(function()
    vim.api.nvim_del_autocmd(autocmd)
  end)
  return function()
    return count
  end
end

t.test('the option is set only when the redirects come or go, in any window', function()
  t.tab()
  local win = vim.api.nvim_get_current_win()
  vim.cmd.split()
  local current = vim.api.nvim_get_current_win()
  local sets = count_sets(win)

  UI.winhighlight.set(win, REDIRECTS, false)
  t.eq(sets(), 0, 'sets taking off redirects the window lacks')

  UI.winhighlight.set(win, REDIRECTS, true)
  t.eq(vim.wo[win].winhighlight, REDIRECTS, 'the window with them on')
  UI.winhighlight.set(win, REDIRECTS, true)
  t.eq(sets(), 1, 'sets putting them on twice')

  UI.winhighlight.set(win, REDIRECTS, false)
  t.eq(vim.wo[win].winhighlight, '', 'the window with them off')
  UI.winhighlight.set(win, REDIRECTS, false)
  t.eq(sets(), 2, 'sets taking them off twice')

  t.eq(vim.api.nvim_get_current_win(), current, 'the current window')
  t.eq(vim.wo[current].winhighlight, '', 'the current window, untouched')
end)

t.test("the window's own redirects survive the redirects coming and going", function()
  t.tab()
  local win = vim.api.nvim_get_current_win()
  vim.wo[win][0].winhighlight = 'Normal:NormalFloat'

  UI.winhighlight.set(win, REDIRECTS, true)
  t.eq(vim.wo[win].winhighlight, 'Normal:NormalFloat,' .. REDIRECTS, 'after one')

  vim.wo[win][0].winhighlight = vim.wo[win].winhighlight .. ',FloatBorder:Comment'
  UI.winhighlight.set(win, REDIRECTS, false)
  t.eq(vim.wo[win].winhighlight, 'Normal:NormalFloat,FloatBorder:Comment', 'from between two')

  -- Snacks replaces a window's whole option, as a re-shown terminal does
  UI.winhighlight.set(win, REDIRECTS, true)
  vim.wo[win][0].winhighlight = 'Normal:NormalFloat'
  UI.winhighlight.set(win, REDIRECTS, true)
  t.eq(vim.wo[win].winhighlight, 'Normal:NormalFloat,' .. REDIRECTS, 'after a replaced option')
end)

t.test('a float opened from a window with the redirects starts without them', function()
  t.tab()
  local win = vim.api.nvim_get_current_win()
  UI.winhighlight.set(win, REDIRECTS, true)

  -- A new window's buffer takes the window options' global values, copied from that window
  local float = t.float()
  t.eq(vim.wo[float].winhighlight, '', 'the float')
end)
