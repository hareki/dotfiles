# Domain Docs

How the engineering skills should consume this repo's domain documentation when exploring the codebase.

## Before exploring, read these

- **`GLOSSARY-MAP.md`** at the repo root: it points at one `GLOSSARY.md` per context (a config under `packages/`) and says where one context reaches into another. Read each glossary relevant to the topic.
- **`docs/adr/`** at the repo root for decisions that span configs, and **`docs/adr/`** next to a context's `GLOSSARY.md` for decisions scoped to that config. Read the ADRs that touch the area you're about to work in.

If any of these files don't exist, **proceed silently**. Don't flag their absence; don't suggest creating them upfront. The `/domain-modeling` skill (reached via `/grill-with-docs` and `/improve-codebase-architecture`) creates them lazily when terms or decisions actually get resolved.

## File structure

A context's root is the directory holding its `GLOSSARY.md`: the package root for some configs, the config directory inside the package for others. `GLOSSARY-MAP.md` links each one.

```
/
├── GLOSSARY-MAP.md
├── docs/adr/                  # decisions spanning configs
└── packages/
    ├── zsh/
    │   ├── GLOSSARY.md
    │   └── docs/adr/          # zsh-scoped decisions
    └── nvim/.config/nvim/
        ├── GLOSSARY.md
        └── docs/adr/          # nvim-scoped decisions
```

## Use the glossary's vocabulary

When your output names a domain concept (in an issue title, a refactor proposal, a hypothesis, a test name), use the term as defined in the relevant `GLOSSARY.md`. Don't drift to synonyms the glossary explicitly avoids.

If the concept you need isn't in a glossary yet, that's a signal: either you're inventing language the project doesn't use (reconsider) or there's a real gap (note it for `/domain-modeling`).

## Flag ADR conflicts

If your output contradicts an existing ADR, surface it explicitly rather than silently overriding:

> _Contradicts ADR-0007 (event-sourced orders), but worth reopening because…_
