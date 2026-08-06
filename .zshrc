# ---- Homebrew ----------------------------------------------------------------
# This has to come first. oh-my-posh, gnu-getopt and bash >= 4 all live under the
# brew prefix, and macOS's path_helper otherwise leaves /bin ahead of it — which is
# how xbonsai ends up running under bash 3.2 and refusing to start.
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
elif [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi

# ---- PATH --------------------------------------------------------------------
# typeset -U keeps these entries unique, so nested shells stop growing $PATH.
typeset -U path PATH
path=("$HOME/.local/bin" "$HOME/bin" $path)
[[ -d /opt/homebrew/opt/openjdk/bin ]] && path=(/opt/homebrew/opt/openjdk/bin $path)

# ---- Oh My Zsh ---------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"

# oh-my-posh draws the real prompt further down; this is only the fallback.
ZSH_THEME="robbyrussell"

# Update in the background instead of prompting on every shell start.
zstyle ':omz:update' mode auto

# git, docker and asdf ship with Oh My Zsh; mojibake.sh installs the rest.
#
# Two ordering rules, both of which used to be broken here:
#   - this array MUST be set before oh-my-zsh.sh is sourced, or it is silently
#     ignored and only the plugins named above the source line ever load
#   - zsh-syntax-highlighting has to load before zsh-history-substring-search
plugins=(
    git
    docker
    asdf
    zsh-autosuggestions
    zsh-completions
    zsh-syntax-highlighting
    zsh-history-substring-search
)

source $ZSH/oh-my-zsh.sh

# Oh My Zsh runs compinit itself, so there is no autoload/compinit call here.

# Up/down arrow searches history by what's already typed.
if (( $+widgets[history-substring-search-up] )); then
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
fi

# ---- Aliases -----------------------------------------------------------------
# BSD and GNU ls disagree about the colour flag, so ask before assuming.
if ls --color=auto . >/dev/null 2>&1; then
  alias ls='ls -lah --color=auto'
else
  alias ls='ls -lah -G'
fi

alias c='xbonsai.sh -g 40,40 -M 20 -T -L 20'

# ---- Prompt ------------------------------------------------------------------
POSH_THEME="$HOME/.oh-my-posh/themes/mojibake.omp.json"
if (( $+commands[oh-my-posh] )); then
  if [[ -r $POSH_THEME ]]; then
    eval "$(oh-my-posh init zsh --config "$POSH_THEME")"
  else
    # oh-my-posh silently falls back to its stock prompt when --config doesn't
    # resolve, so say something rather than leaving you guessing.
    print -u2 "mojibake: theme not found at $POSH_THEME — re-run mojibake.sh"
    eval "$(oh-my-posh init zsh)"
  fi
else
  print -u2 "mojibake: oh-my-posh is not installed — re-run mojibake.sh"
fi

# ---- Greeting ----------------------------------------------------------------
# Guarded: an unconditional call here printed "command not found: xbonsai.sh"
# before every prompt, and leaked into anything capturing an interactive shell.
if [[ -o interactive ]] && [[ -t 1 ]] && (( $+commands[xbonsai.sh] )); then
  xbonsai.sh -g 40,40 -M 20 -T -L 20
fi
