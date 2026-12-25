-- features.preview.render-markdown-nvim on a long file: measuring a rendered buffer's height, as
-- satellite.nvim does on the first scroll, stays fast. Neovim's own per-row conceal pass is what
-- freezes it, so a new nightly can bring the freeze back with no change here

local t = require('tests.lib.helpers')

-- Far from both sides: the lookup takes a few ms, and seconds once the per-row pass runs
local LIMIT_MS = 500

--- A markdown file of `count` list items, a json fence on its first screen
--- @param count integer
--- @return string[]
local function long_markdown(count)
  local lines = { '# Title', '', '```json', '{ "key": "value" }', '```', '' }
  for item = 1, count do
    lines[#lines + 1] = string.format('- **Item %d** with `code` and a [link](https://a.b)', item)
  end
  return lines
end

t.test('a long rendered file is measured without a freeze', function()
  local buf = t.file('long.md', long_markdown(2000))
  t.wait_for(function()
    return vim.wo.conceallevel > 0
  end, 'the buffer to render')

  local languages = t.ok(vim.treesitter.get_parser(buf)):children()
  t.ok(languages.json, 'the json fence is parsed')

  local start = vim.uv.hrtime()
  vim.api.nvim_win_text_height(0, {})
  local elapsed_ms = (vim.uv.hrtime() - start) / 1e6
  t.ok(elapsed_ms < LIMIT_MS, string.format('measuring the height took %d ms', elapsed_ms))
end)
