# AGENTS.md

## Overview

Personal dotfiles for one macOS machine. Each directory in `packages/` is a GNU Stow package that `sync-dots <package>` links into `$HOME`, minus what `packages/stow/.stow-global-ignore` lists; the README's File Structure maps where each one lands. Inside a package, a path into another package starts at that package's name (`zsh/.config/zsh/keymaps.zsh`), relative to `packages/`. [GLOSSARY-MAP.md](./GLOSSARY-MAP.md) points at each config's glossary and where one config reaches into another.

## Agent Setup

- **Per-config instructions** live in `.claude/rules/<config>.md`. Each has a `paths:` glob, so it loads the first time a file of that config is read or edited. Paths inside one, and in the docs and skills it leads to, are relative to that config's root.
- **Skills** live in `.agents/skills/<name>/SKILL.md`, one level deep (deeper ones are never found), each with a `paths:` glob that keeps it out of the listing until its config is touched.
- A config with a `docs/` directory keeps its rules there, one file per kind of change, written for people and agents alike. Its skills point the agent at a doc and hold only the agent's own steps and checks, so a new convention goes in a doc.

Keep every line of these files under 1000 characters and edit them through anchored replacements against a fresh read, since some views trim longer lines and a trimmed copy written back once deleted a rule.

## Agent skills

### Issue tracker

GitHub Issues on `hareki/dotfiles`, through the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels, each named after its role: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Multi-context: `GLOSSARY-MAP.md` points at one glossary per config. See `docs/agents/domain.md`.
