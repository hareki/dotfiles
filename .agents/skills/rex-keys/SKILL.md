---
name: rex-keys
description: Key bindings in this Rex config, and the keys they pass to the programs running in panes. Use when adding or changing a binding.
paths:
  - "packages/rex/.config/rex/**"
---

# Keys

1. Read [`docs/conventions/keys.md`](../../../packages/rex/.config/rex/docs/conventions/keys.md).
2. Name in your report every default shortcut a new binding shadows (Shadowed defaults).

## Check

1. Every key a binding sends carries its program comment, and the program it names listens for that exact key in its own file (Files outside this config). For nvim, nvim's `tests/run.sh entry-points` passes.
2. `rex keymap` lists the binding, and for a sent key, a `/bin/cat -v` probe pane shows the bytes the program expects (the `rex-testing` skill).
