local fs, uv = vim.fs, vim.uv

-- lspconfig probes ngserver's deps from exepath(), but the mise shim's realpath is `mise` itself;
-- spawn the install `mise which` picks (the npm store is the package realpath's grandparent)
--- @param root_dir string
--- @return string ngserver
--- @return string? bundle
local function resolve_ngserver(root_dir)
  local which = vim.system({ 'mise', 'which', 'ngserver' }, { cwd = root_dir, text = true }):wait()
  if which.code ~= 0 then
    return 'ngserver', nil
  end

  -- <install>/node_modules/.bin/ngserver => <install>/node_modules/@angular/language-server
  local bin = vim.trim(which.stdout)
  local pkg = fs.joinpath(fs.dirname(fs.dirname(bin)), '@angular', 'language-server')
  local real = uv.fs_realpath(pkg)
  return bin, real and fs.dirname(fs.dirname(real))
end

return {
  opts = {
    -- Its filetypes include plain ts/html, so ngserver would otherwise spawn in every such project
    workspace_required = true,

    -- ngserver finds the project of a template opened before its .ts only under the `html` id
    get_language_id = function(_, filetype)
      return filetype == 'htmlangular' and 'html' or filetype
    end,

    cmd = function(dispatchers, config)
      local root_dir = config.root_dir
      local ngserver, ng_bundle = resolve_ngserver(root_dir)

      -- The bundle alone, as in Angular's VS Code extension: the server calls methods that a
      -- project's older language service lacks, and it detects the project's Angular version itself
      local probe = ng_bundle or fs.joinpath(root_dir, 'node_modules')
      local cmd = { ngserver, '--stdio', '--tsProbeLocations', probe, '--ngProbeLocations', probe }

      -- Spawn in the project so mise resolves `node` from the config that picked ngserver
      return vim.lsp.rpc.start(cmd, dispatchers, { cwd = root_dir })
    end,
  },
}
