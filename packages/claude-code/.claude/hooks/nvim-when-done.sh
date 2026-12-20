#!/bin/bash
# Tells nvim once the main agent is done, so its statusline can flag that while the agent's
# pane is hidden

. "$(dirname "$0")/done-gate.sh"

# The server of the nvim that started this Claude, in a terminal of its own or, through
# claudecode.nvim's `env`, in its agent pane; one started anywhere else has none. A background
# session has its daemon's environment instead, so it reaches the nvim of the Claude that
# started the daemon, if any
[ -n "$NVIM" ] || exit 0

# nvim acts only on the finish of its pane's Claude, which it knows by pid: a Claude the pane's
# own started, or a background session's daemon, has the same $NVIM. Backgrounded with its
# streams detached, like bell.sh's afplay: a busy nvim answers late, and Claude holds the turn
# open until the hook exits
"${MISE_DATA_DIR:-$HOME/.local/share/mise}/installs/neovim/nightly/bin/nvim" --headless --server "$NVIM" --remote-expr "v:lua.require'features.ai.claudecode-nvim.done'.mark('$CLAUDE_PID')" </dev/null >/dev/null 2>&1 &
