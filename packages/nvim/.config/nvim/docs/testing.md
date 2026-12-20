# Testing

Every test runs in a headless nvim. Each script below gives its usage in its header.

## Pick by question

- **Does it still work?** `tests/run.sh` runs the test files.
- **What does nvim do here?** `tests/probe.sh` runs a one-off Lua payload in nvim booted the way a test file's is.
- **Did the refactor change anything?** `tests/ab.sh` diffs the A/B dump of a revision (default `HEAD`) against the working tree's. Two boots of one config dump identically.

## Writing a test

A test file registers its tests through `tests/lib/helpers.lua` and drives modules through the interface their callers use (`tests/popup.lua` is the model).

What only nvim's main loop does (Terminal mode, the keys a cursor replays) runs in a child nvim from `t.child()`, which the test runs Lua in and types keys into. Every nvim a test runs in, a child and a boot a test starts itself included, finishes its startup through `tests/lib/startup.lua`, so a rule for all of them goes there.
