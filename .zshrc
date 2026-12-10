# Source environment variables
if [ -f ~/.env ]; then
    . ~/.env
fi

# Dotfiles management
alias dotfiles='git --git-dir=$HOME/.dotfiles --work-tree=$HOME'
alias dotprivate='git --git-dir=$HOME/.dotfiles-private --work-tree=$HOME'

# PATH
export PATH="$HOME/bin:$HOME/.local/bin:$HOME/code/skills/bin:$PATH"

# asdf shims
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

# playwright-cli defaults to Google Chrome; use Playwright's bundled Firefox where Chrome is absent.
[[ -d "/Applications/Google Chrome.app" ]] || export PLAYWRIGHT_MCP_BROWSER=firefox

# pnpm
export PNPM_HOME="/Users/narthur/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# Podman as Docker host. Fixed path rather than `podman machine inspect`, which is
# slow on every shell start. getconf gives the real per-user temp dir even if $TMPDIR is overridden.
export DOCKER_HOST="unix://$(getconf DARWIN_USER_TEMP_DIR)podman/podman-machine-default-api.sock"

# zoxide - must be last
autoload -Uz compinit && compinit
eval "$(zoxide init zsh)"

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# Vite+ bin (https://viteplus.dev)
# Vite+ env: ~/.vite-plus for installs that predate its XDG split layout
for f in "$HOME/.config/vite-plus/env" "$HOME/.vite-plus/env"; do [ -f "$f" ] && { . "$f"; break; }; done

# Starship prompt - must be last
eval "$(starship init zsh)"

# --- Interactive shell upgrades (fzf-tab, fzf, zsh-autosuggestions, atuin) ---
# order matters: fzf-tab needs compinit first; atuin after fzf so it wins Ctrl-R
source /opt/homebrew/opt/fzf-tab/share/fzf-tab/fzf-tab.zsh
source <(fzf --zsh)
source /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh
eval "$(atuin init zsh)"

# Disable Claude Code mouse click capture (stops accidental prompt submits; keeps scroll + restores terminal link/text selection)
export CLAUDE_CODE_DISABLE_MOUSE_CLICKS=1

# Claude's UI runs at normal priority so typing stays responsive; only the commands it runs (tests, builds) are capped at utility QoS
export CLAUDE_CODE_SHELL_PREFIX="$HOME/.local/bin/claude-shell-prefix"
