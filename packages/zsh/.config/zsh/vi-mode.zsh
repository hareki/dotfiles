bindkey -v

# 10ms, so <Esc> switches modes at once; escape sequences still match, arriving in one burst
KEYTIMEOUT=1

# `zle .$WIDGET` runs the builtin the invoked widget shadows. A cancelled yank (`h` then Esc)
# skips the copy (the old yank would land on the clipboard) but exits 0, or zle would beep
vi_yank_osc52() { if zle .$WIDGET; then printf '\e]52;c;%s\a' "$(printf %s "$CUTBUFFER" | base64)"; fi }

zle -N vi-yank vi_yank_osc52
zle -N vi-yank-whole-line vi_yank_osc52
# Visual `x` deletes the selection and copies it the same way
zle -N kill-region vi_yank_osc52
bindkey -M visual 'x' kill-region

vi_put_smart() {
  # Paste from the system clipboard locally; over SSH, from zle's own cut buffer
  if [[ -z $SSH_TTY ]]; then
    local prev=$CUTBUFFER; CUTBUFFER="$(pbpaste)"; zle .$WIDGET; CUTBUFFER=$prev
  else
    zle .$WIDGET
  fi
}

zle -N vi-put-after vi_put_smart
zle -N vi-put-before vi_put_smart

# hjkl are unused (arrow keys come from keyboard layers), so h = yank and k = put.
# In normal mode `h` is the yank operator, so `hh` yanks the whole line
bindkey -M visual 'h' vi-yank
bindkey -M visual 'k' vi-put-after
bindkey -M vicmd  'h' vi-yank
bindkey -M vicmd  'k' vi-put-after

# Native visual-line-mode leaves mark==cursor, highlighting nothing on a single-line buffer
select_whole_line() { zle .beginning-of-line; zle .visual-mode; zle .end-of-line }
zle -N select-whole-line select_whole_line
bindkey -M vicmd  'V' select-whole-line

# Catppuccin Mocha Yellow on a Surface1/Surface2 shade; bg alone can't keep the text's color
zle_highlight=(region:bg=#5b5452,fg=#f9e2af paste:none)
