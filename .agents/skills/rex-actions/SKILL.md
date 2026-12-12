---
name: rex-actions
description: Custom actions in this Rex config. Use when adding or changing an action.
paths:
  - "packages/rex/.config/rex/**"
---

# Actions

1. Read [`docs/conventions/actions.md`](../../../packages/rex/.config/rex/docs/conventions/actions.md). A key the action binds follows the `rex-keys` skill.
2. Look up every Rex API the action calls before using it: no type definitions cover them.

## Check

1. Check every `title` you wrote or changed word by word against the title-case rule. A capitalized "Under" or "After" is correct, and the lowercase one is the violation.
2. Run the action with `rex do` against a probe session, unless it queues a client action that stays untested live (the `rex-testing` skill).
