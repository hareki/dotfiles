# Heals a prompt gone dead (keys echo until Ctrl+C) after an exiting node process
# restores its cooked startup termios: an empty `zle -M` takes Ctrl+C's path to raw mode

zmodload zsh/sched
zmodload -F zsh/system p:sysparams

_tty_guard_tick() {
  # Forked copies of this shell (zpty children run zle too) inherit the sched entry
  [[ $sysparams[pid] == $_tty_guard_pid ]] || return 0
  sched +2 _tty_guard_tick
  zle || return 0
  local g
  g=$(command stty -f $TTY -g 2>/dev/null) || return 0
  local lflag=${${g#*:lflag=}%%:*}
  # ICANON (0x100) or ECHO (0x8) set while zle is reading: cooked
  (( 0x$lflag & 0x108 )) || return 0
  zle -M ''
}

_tty_guard_pid=$sysparams[pid]
sched +2 _tty_guard_tick

# Rex blinks the cursor only while a program asks for it, and an exiting nvim leaves a steady
# block (`\e[2 q`) that outlives it, so every prompt asks for the blinking block again.
# TODO: drop this hook once Rex can force the blink: https://discord.com/channels/1546797889009881158/1567382345114190024
_tty_guard_cursor() { printf '\e[1 q' }
add-zsh-hook precmd _tty_guard_cursor
