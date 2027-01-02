#!/bin/zsh -f

# @raycast.schemaVersion 1
# @raycast.title Focus Slack
# @raycast.mode silent
# @raycast.packageName Ardia
# @raycast.icon 💼

# Goes through the ardia command rather than a zsh socket of its own: Ardia asks
# before every control connection from a program it can't recognize by its
# signature, and /bin/zsh is one. The installer puts ardia in ~/.local/bin,
# which Raycast's PATH lacks.
path=(~/.local/bin $path)

# A refused method exits 1 with Ardia's message on stderr, the line Raycast
# shows.
request() {
  response=$(ardia call $1 --params $2 --json) || exit 1
}

request workspace '{}'

# Every window lists its own copy of the Top Apps, but a tab's live page moves
# to whichever window shows it, so the window with the most tabs comes first,
# and the last focused one wins a tie. A window's spaces follow the profile
# order.
slack=$(jq -r 'first(.windows
  | sort_by(-([.spaces[].tabs[]] | length), (.focused | not))[]
  | .id as $window | .spaces[].topApps[]
  | select(.url | startswith("https://app.slack.com/")) | "\($window) \(.id)")' <<<$response) || exit 1
read -r window tab <<<$slack

if [[ -z $tab ]]; then
  echo "No Slack tab in Ardia's Top Apps" >&2
  exit 1
fi

fail_unless_ok() {
  if ! jq -e .ok >/dev/null <<<$response; then
    jq -r .error.message <<<$response >&2
    exit 1
  fi
}

# Activating switches the window to the tab's profile, but never focuses it.
request apply '{"ops":[{"op":"tab.activate","tab":"'$tab'"}]}'
fail_unless_ok

# Brings the window, and Ardia with it, to the front.
request windows.focus '{"window":"'$window'"}'
fail_unless_ok
