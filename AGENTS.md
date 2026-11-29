# AGENTS.md

## Overview

Personal dotfiles for one macOS machine. Each top-level directory is a GNU Stow package that `sync-dots <package>` links into `$HOME`, minus what `stow/.stow-global-ignore` lists; the README's File Structure maps where each one lands. [GLOSSARY-MAP.md](./GLOSSARY-MAP.md) points at each config's glossary and where one config reaches into another.

## Agent Setup

Claude Code starts at this root, the only place it reads `.mcp.json` and `.claude/settings.json` from. `CLAUDE.md` is a symlink to this file and `.claude/skills` to `.agents/skills`: edit the real files.

- **Per-config instructions** live in `.claude/rules/<config>.md`. Each has a `paths:` glob, so it loads the first time a file of that config is read or edited. Paths inside one, and in the docs and skills it leads to, are relative to that config's root.
- **Skills** live in `.agents/skills/<name>/SKILL.md`, one level deep (deeper ones are never found), each with a `paths:` glob that keeps it out of the listing until its config is touched.
- A config with a `docs/` directory keeps the rules for one kind of change there, one file per topic, written for people and agents alike. Its skills point the agent at a doc and hold only the agent's own steps and checks, so a new convention goes in a doc.

Keep every line of these files under 1000 characters and edit them through anchored replacements against a fresh read, since some views trim longer lines and a trimmed copy written back once deleted a rule.
