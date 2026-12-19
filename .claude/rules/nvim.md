---
paths:
  - "packages/nvim/.config/nvim/**"
---

# Neovim config

## Overview

Personal Neovim 0.13+ configuration using the lazy.nvim plugin manager, in `packages/nvim/.config/nvim/` (stowed to `~/.config/nvim`). Paths below, and in its docs and skills, are relative to that directory. `GLOSSARY.md` defines the terms this file, the docs, the skills and the code use.

The rules for one kind of change live in `docs/`: conventions in `docs/conventions/`, the testing guide beside them.

## LuaLS Diagnostics

The LuaLS diagnostics surfaced to you come from the `nvim-lua-lsp@dotfiles` plugin, which gives the server LuaJIT, Neovim's runtime and the lazy plugin dir, so its reports are real, except in scratch files outside the repo, where it flags the globals from `config/globals.lua` as undefined. When it flags `vim` itself as an undefined global, the session runs the official `lua-lsp` instead (started outside the dotfiles), and its `undefined-global`, `undefined-doc-name` and `undefined-field` reports on `vim` or plugin names and types are **false positives**: ignore them.

The reports from the user's nvim (`mcp__ide__getDiagnostics`, or pasted) come from its lua_ls, which lazydev gives a plugin only once an open buffer pulls it in (a `require`, a `--- @module`, or the word `Snacks`), while LuaLS also checks the files that are not open:

- **Plugin types**: a file whose annotations name a plugin's types pulls that plugin in itself, through `--- @module '<module>'` when it requires none of its modules; otherwise nvim flags them `undefined-doc-name` when the file is open alone. The plugin server above holds every plugin, so it never reports this
- **Unopened files**: an `undefined-doc-name` on a file that is not open, for a plugin that file pulls in, is a false positive: no open buffer has pulled the plugin in yet
- **`vim.iter`**: LuaLS cannot follow 0.13's generics. A callback's params stay `V1` until a `--- @param` types them (one above the statement reaches the callback only when the callback starts on that line); `find` counts as one or two values, too many in a `fun(): T?` closure; a `map` callback must return two values, even with its own `@return`. A plain loop clears the last two
- **Whole-tree check**: mirror nvim's lua_ls with `lua-language-server --check` (`--check_format=json`) on a copy of the config holding an in-root `.luarc.json`: `runtime.version` LuaJIT, `runtime.path` `?.lua`, `?/init.lua`, `lua/?.lua`, `lua/?/init.lua`, `runtime.pathStrict` true, and `workspace.library` `~/.local/share/mise/installs/neovim/nightly/share/nvim/runtime/lua`, `${3rd}/luv/library` and every `~/.local/share/nvim/lazy/*/lua`. For **Plugin types**, run it again with the runtime alone and map each `undefined-doc-name` to the plugin declaring that `@class` or `@alias`: the ones the file does not pull in are the reports to fix. LuaLS rewrites any argument containing `--config`, so `cd` into the copy and pass relative paths

## Code Style

Before writing or reviewing Lua, or naming a file or directory, read `docs/conventions/code-style.md`.

- **Nerd Font glyphs**: change a file that holds them (`config/icons.lua` among them) through anchored replacements, never a full rewrite, which has silently dropped private-use glyphs; a glyph can display as an empty string, so check one with `xxd` before treating it as empty

## Commands

- **Format**: run `stylua .` after editing Lua
- **Test**: boot headless nvim only through `tests/run.sh`, `tests/probe.sh` or `tests/ab.sh` (a test file may start a child nvim from inside such a boot, which inherits its environment), which apply the rules in `tests/lib/env.sh`, each of which cost a real incident: never override `XDG_DATA_HOME`, never dump the environment, and end a boot with `os.exit`
