; TODO: delete once https://github.com/HiPhish/rainbow-delimiters.nvim/pull/229 is merged
; The plugin's own query does not compile against the rewritten Vim grammar. Not in after/queries,
; since Neovim takes the first query file it finds

(list
  "[" @delimiter
  "]" @delimiter) @container

(dictionary
  "{" @delimiter
  (dictionary_entry
    ":" @delimiter)?
  "}" @delimiter) @container

(call_expression
  "(" @delimiter
  ")" @delimiter) @container

(parenthesized_expression
  "(" @delimiter
  ")" @delimiter) @container
