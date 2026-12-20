-- One headless boot for run.sh, ab.sh and probe.sh (tests/lib/env.sh), from `-c` before VimEnter:
-- finish the startup a UI session gets (tests/lib/startup.lua), run $NVIM_TEST_PAYLOAD, exit with
-- its status

local source = debug.getinfo(1, 'S').source:sub(2)
-- The config holding this harness, which for ab.sh's HEAD copy is not the config under test
local harness_root = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(source)))
package.path = harness_root .. '/?.lua;' .. package.path

local helpers = require('tests.lib.helpers')

--- @param text string
local function out(text)
  io.stdout:write(text)
  io.stdout:flush()
end

local function main()
  dofile(helpers.startup_file)

  local payload = assert(vim.env.NVIM_TEST_PAYLOAD, 'NVIM_TEST_PAYLOAD is unset')
  local ok, err = xpcall(dofile, debug.traceback, payload)
  if not ok then
    out(string.format('ERROR %s\n%s\n', payload, err))
    os.exit(2)
  end

  local failed = helpers._run(out)
  os.exit(failed > 0 and 1 or 0)
end

vim.api.nvim_create_autocmd('VimEnter', {
  once = true,
  callback = function()
    helpers.startup_modules = vim.tbl_keys(package.loaded)
    vim.schedule(main)
  end,
})
