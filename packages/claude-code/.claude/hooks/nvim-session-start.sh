#!/bin/bash
# Tells nvim which session this Claude runs, so the agent pane of the next nvim in that
# directory resumes it (nvim's `features/ai/claudecode-nvim/session.lua`)

# The server of the nvim that started this Claude, in a terminal of its own or, through
# claudecode.nvim's `env`, in its agent pane; one started anywhere else has none
[ -n "$NVIM" ] || exit 0

{
  read -r session_id
  read -r transcript
} < <(jq -r '.session_id, .transcript_path')

# A quote is doubled inside the expression's strings
transcript=${transcript//\'/\'\'}

# nvim keeps the report only from its pane's Claude, which it knows by pid: a Claude the pane's
# own started, or a background session's daemon, has the same $NVIM. Backgrounded with its streams
# detached, like nvim-when-done.sh: Claude holds its start until the hook exits
"${MISE_DATA_DIR:-$HOME/.local/share/mise}/installs/neovim/nightly/bin/nvim" --headless --server "$NVIM" --remote-expr "v:lua.require'features.ai.claudecode-nvim.session'.report('$session_id', '$transcript', '$CLAUDE_PID')" </dev/null >/dev/null 2>&1 &
