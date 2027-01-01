<h1 align="center">hareki's dotfiles</h1>

<hr>

<h4 align="center">
  <a href="#-getting-started">Install</a>
  ·
  <a href="#-packages">Packages</a>
  ·
  <a href="#-docs">Docs</a>
</h4>

<div align="center"><p>
    <a href="#-packages">
      <img alt="24 packages" src="https://img.shields.io/badge/packages-24-89b4fa?style=for-the-badge&logo=gnubash&logoColor=D9E0EE&labelColor=302D41" />
    </a>
    <a href="https://github.com/hareki/dotfiles/commits/main">
      <img alt="Last commit" src="https://img.shields.io/github/last-commit/hareki/dotfiles?style=for-the-badge&logo=starship&color=8bd5ca&logoColor=D9E0EE&labelColor=302D41" />
    </a>
    <a href="https://github.com/hareki/dotfiles/blob/main/LICENSE.md">
      <img alt="License" src="https://img.shields.io/github/license/hareki/dotfiles?style=for-the-badge&logo=starship&color=ee999f&logoColor=D9E0EE&labelColor=302D41" />
    </a>
</p></div>

The configs for my macOS machine, one [GNU Stow](https://www.gnu.org/software/stow/) package per
tool, all in `packages/`. Each package mirrors its destination under `$HOME`, so
`packages/nvim/.config/nvim` links to `~/.config/nvim` and `packages/zsh/.zshrc` to `~/.zshrc`.

## ✨ Features

- 🚀 Neovim starts in ~28ms and zsh reaches its first prompt in ~45ms
- ⌨️ Rex sends each <kbd>Cmd</kbd> key as the key Neovim, zsh or Claude Code binds, and Neovim hands pane navigation back to Rex at its edge
- 🧩 lazygit's diff panel is drawn by codediff.nvim's diff engine, which a headless Neovim daemon runs
- 🤖 Claude Code's settings, hooks, status line and theme, plus one skill set shared by every agent
- 🍴 Plugin and tool forks under `hareki/*`, each rebased onto upstream by `sync-forks`
- 🎨 Catppuccin Mocha across Neovim, Rex, lazygit, fzf, atuin, bat, eza and Claude Code

## 🤔 What is it?

- A personal setup for one machine: macOS, Homebrew at `/opt/homebrew/`, Rex, mise. It is
  public so the ideas can be borrowed, not installed as is.

- Every package is a plain Stow package. `packages/stow/.stow-global-ignore` keeps each package's
  README, AGENTS.md, docs and tests out of `$HOME`, so a package can carry its own docs and test
  suite next to the config it deploys.

- Neovim, zsh, lazygit's codediff and Hammerspoon have their own test suites, which boot the
  config in scratch environments. Neovim and zsh also have a `tests/ab` script that diffs what
  two revisions define, so a refactor can show it changed nothing.

## ⚡️ Requirements

- **macOS** with **[Homebrew](https://brew.sh/)** at `/opt/homebrew/`
- **[GNU Stow](https://www.gnu.org/software/stow/)**
- **[Rex](https://www.superlogical.com/rex)** and a **[Nerd Font](https://www.nerdfonts.com/)** ([Maple Mono NF](https://github.com/subframe7536/maple-font))
- **[mise](https://mise.jdx.dev/)** for the language toolchains and the tools Homebrew can't supply

Each package's own requirements are in its README: [nvim](./packages/nvim/README.md#%EF%B8%8F-requirements), [zsh](./packages/zsh/README.md#%EF%B8%8F-requirements).

## 🚀 Getting Started

`sync-dots` expects the clone at `~/Repositories/personal/dotfiles`, and stows from its
`packages/` (`$STOW_DIR`).

<details><summary>Install with Stow</summary>

- Clone the repo:

  ```sh
  git clone https://github.com/hareki/dotfiles ~/Repositories/personal/dotfiles
  ```

- Install the Homebrew packages the configs run on, Stow and mise among them:

  ```sh
  brew bundle --file ~/Repositories/personal/dotfiles/packages/homebrew/.config/homebrew/Brewfile
  ```

- Link `stow` first, in a call of its own, so its ignore list applies to the packages after it,
  then `zsh` with `p10k`, the prompt config its `.zshrc` sources. Stow refuses to replace a real
  file, so move any conflicting config out of the way:

  ```sh
  stow -d ~/Repositories/personal/dotfiles/packages -t ~ stow
  stow -d ~/Repositories/personal/dotfiles/packages -t ~ zsh p10k
  ```

- Open a new shell and link the rest:

  ```sh
  sync-dots all
  ```

</details>

<details><summary>Using <code>sync-dots</code></summary>

`sync-dots` (autoloaded from `packages/zsh/.config/zsh/functions/sync-dots`) runs stow with
`packages/` and `$HOME` filled in, and completes package names. It restows, which also removes the
links into `packages/` that point at nothing, such as a removed package's. A package is a
directory git has a file in, so `all` unstows a removed package's directory that stays behind with
only ignored files (`.DS_Store`):

```sh
# One package
sync-dots nvim

# Several
sync-dots zsh rex lazygit mise atuin

# Every package directory in $STOW_DIR
sync-dots all

# The same thing with plain stow, which reads $STOW_DIR as its stow directory
stow -R -t ~ nvim
```

</details>

## 📦 Packages

### Editor and terminal

- **[nvim](./packages/nvim/)**: a from-scratch Lua config on lazy.nvim, one spec file per plugin, one float layout for the picker, the file tree and their previews
- **[rex](./packages/rex/)**: the terminal and multiplexer, configured in Lua, prefix <kbd>Cmd-d</kbd>

### Shell

- **[zsh](./packages/zsh/)**: one static Antidote bundle, a local `_evalcache`, autoloaded functions, vi mode with OSC52 yank
- **p10k**: the powerlevel10k prompt
- **zsh-patina**: syntax highlighting theme and config
- **atuin**: shell history search
- **television**: fuzzy finder channels for files, repos and these dotfiles
- **eza**, **bat**, **tealdeer**, **fastfetch**: `ls`, `cat`, `tldr` and `neofetch` replacements

### Git

- **[lazygit](./packages/lazygit/)**: Neovim as the editor, and the codediff renderer for the diff panel
- **git**: global attributes
- **ssh**: host config

### Toolchains and formatters

- **homebrew**: the Brewfile of what the configs run on, which `brew bundle --global` reads
- **mise**: the runtimes, plus the tools that need a pinned version or that Homebrew lacks; the rules for which manager gets a tool head its config
- **prettier**, **tombi**, **typos**: global configs for the formatters and the spell checker
- **mermaid-cli**: the render config and a Puppeteer config that uses the system Chrome

### AI agents

- **claude-code**: Claude Code's settings, keybindings, hooks, status line and theme
- **agents**: the instructions and skills every agent shares. `claude-code/.claude/CLAUDE.md` and `skills/` link here

### macOS

- **[hammerspoon](./packages/hammerspoon/)**: trackpad gestures, a two-finger double tap for <kbd>Cmd-W</kbd> and a three-finger one for <kbd>Cmd-Shift-T</kbd>, and the Spotlight key on Tinycast
- **scripts**: Raycast script commands to cycle the audio output, focus Slack, toggle sleep prevention and toggle the VPN

### Repo plumbing

- **stow**: the global ignore list that keeps package docs and tests out of `$HOME`
- **.claude, .agents, .mcp.json**: the agent setup for working on this repo, not stowed: settings, the codegraph MCP server, and per-config rules and skills that load once that config's files are touched ([AGENTS.md](./AGENTS.md))
- **bin**: wrappers in `~/.local/bin/shims` that pin a binary, add default flags or set the env for `codegraph`, `mmdc`, `nvim-claude` and the lazygit diff renderer

## 📂 File Structure

<pre>
dotfiles
├── packages                        the Stow packages, the only part stowed
│   ├── nvim/.config/nvim           => ~/.config/nvim
│   ├── zsh/                        => ~/.zshenv, ~/.zshrc, ~/.config/zsh
│   ├── rex/.config/rex             => ~/.config/rex
│   ├── lazygit/.config/lazygit     => ~/.config/lazygit
│   ├── claude-code/.claude         => ~/.claude
│   ├── agents/.agents              => ~/.agents
│   ├── hammerspoon/.hammerspoon    => ~/.hammerspoon
│   ├── bin/.local/bin/shims        => ~/.local/bin/shims
│   ├── stow/.stow-global-ignore    => ~/.stow-global-ignore
│   └── ...                         the other packages, same pattern
├── .claude, .agents                the agent setup for this repo
└── GLOSSARY-MAP.md                 how the packages' glossaries relate
</pre>

## 📚 Docs

- **[packages/nvim/README.md](./packages/nvim/README.md)**: the Neovim config, its plugins and its conventions
- **[packages/zsh/README.md](./packages/zsh/README.md)**: the zsh config, its commands and its startup measurements
- **[packages/rex/README.md](./packages/rex/README.md)**: the Rex config, its keybindings and its settings record
- **[packages/lazygit/GLOSSARY.md](./packages/lazygit/GLOSSARY.md)**: lazygit's edit commands and the codediff renderer
- **[packages/hammerspoon/README.md](./packages/hammerspoon/README.md)**: setup and the tests
- **[GLOSSARY-MAP.md](./GLOSSARY-MAP.md)**: the glossary of each config and where one config reaches into another

## 📄 License

[MIT](./LICENSE.md)
