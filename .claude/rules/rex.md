---
paths:
  - "packages/rex/.config/rex/**"
---

# Rex config

## Overview

Personal config for Rex, the terminal multiplexer app (`TERM_PROGRAM=rex`), in `packages/rex/.config/rex/`. Stow links that directory to `~/.config/rex`, where Rex reads `init.lua`. Paths below, and in its docs and skills, are relative to it.

The rules for one kind of change live in `docs/`: conventions in `docs/conventions/`, the testing guide beside them.

Rex's API ships no type definitions: `.luarc.json` declares only the `rex` global, so LuaLS checks none of its fields. Look an API up before using it: the `superlogical` MCP server (`search_docs`, `read_doc`), or `https://www.superlogical.com/rex/docs/llms-full.txt`; `rex actions --json` lists the actions a client or the server offers.

## Code Style

Before writing or reviewing Lua, or naming a file, read `docs/conventions/code-style.md`.

## Tests

Run every live test in a probe session, never the user's (`docs/testing.md`). Leave actions that queue `client.tab.close`, `client.close` or `client.setting.*` untested live: they go to the user's one app client even from `rex do`, and the auto-mode classifier refuses `client.setting.*` probes.
