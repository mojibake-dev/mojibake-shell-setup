#!/usr/bin/env bash
set -euo pipefail

# Locate the checkout before anything else — every copy and symlink below needs it.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" && pwd -P)"
for f in .zshrc mojibake.omp.json xbonsai.sh; do
  if [ ! -f "$SCRIPT_DIR/$f" ]; then
    echo "Can't find $f next to this script (looked in '$SCRIPT_DIR')." >&2
    echo "Run ./mojibake.sh from inside the checkout, not through a pipe." >&2
    exit 1
  fi
done

warn() { echo "warning: $*" >&2; }

# Determine OS
tmp_os=$(uname | tr '[:upper:]' '[:lower:]')
case "$tmp_os" in
  linux) OS=linux ;;
  darwin) OS=osx ;;
  *) echo "Unsupported OS: $tmp_os" >&2; exit 1 ;;
esac

# 0) Machine name. macOS keeps three of these and only HostName is the one the shell,
# ssh and the prompt use — renaming in System Settings sets the other two, which is why
# a machine you already renamed can still greet you as "Mac". Empty input changes
# nothing, and we only ask when there's a terminal to ask at.
if [ -t 0 ]; then
  echo
  if [ "$OS" = osx ]; then
    host_now="$(scutil --get HostName 2>/dev/null || true)"
    [ -n "$host_now" ] || host_now="not set (derived from the network as '$(hostname -s)')"
    echo "Machine name"
    echo "  ComputerName:  $(scutil --get ComputerName 2>/dev/null || echo '?')"
    echo "  LocalHostName: $(scutil --get LocalHostName 2>/dev/null || echo '?')"
    echo "  HostName:      $host_now"
  else
    echo "Machine name: $(hostname)"
  fi

  while :; do
    printf 'Rename this machine (letters, digits, hyphens — empty to leave it alone): '
    read -r new_host || new_host=""
    if [ -z "$new_host" ]; then
      echo "Leaving the machine name alone."
      break
    fi
    if ! printf '%s' "$new_host" | grep -Eq '^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$'; then
      echo "  '$new_host' isn't a valid hostname — letters, digits and hyphens only," >&2
      echo "  no spaces or dots, and it can't start or end with a hyphen." >&2
      continue
    fi
    if [ "$OS" = osx ]; then
      # Set all three so the prompt, Finder and Bonjour finally agree with each other.
      if sudo scutil --set HostName "$new_host" \
        && sudo scutil --set LocalHostName "$new_host" \
        && sudo scutil --set ComputerName "$new_host"; then
        echo "Renamed to $new_host — open a new shell to see it in the prompt."
      else
        warn "couldn't rename (needs sudo). Run it yourself: sudo scutil --set HostName $new_host"
      fi
    elif command -v hostnamectl &>/dev/null; then
      sudo hostnamectl set-hostname "$new_host" \
        && echo "Renamed to $new_host" \
        || warn "couldn't rename (needs sudo)"
    else
      { sudo hostname "$new_host" && printf '%s\n' "$new_host" | sudo tee /etc/hostname >/dev/null; } \
        && echo "Renamed to $new_host" \
        || warn "couldn't rename (needs sudo)"
    fi
    break
  done
  echo
fi

# 0b) Bootstrap Homebrew on macOS. This has to run BEFORE package-manager detection,
# otherwise a fresh Mac falls straight through to "no supported package manager".
if [ "$OS" = osx ] && ! command -v brew &>/dev/null; then
  echo "Homebrew not found, installing"
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
  command -v brew &>/dev/null || { echo "Homebrew install failed" >&2; exit 1; }
fi

# 1) Install zsh. macOS already ships one, so only reach for the package manager
# when zsh is genuinely missing. The package manager is looked for only then: NixOS
# has none of these and declares zsh itself.
if ! command -v zsh &>/dev/null; then
  PKG_MANAGER=""
  if command -v brew &>/dev/null; then
    PKG_MANAGER="brew"
  elif command -v apt-get &>/dev/null; then
    PKG_MANAGER="apt-get"
  elif command -v pacman &>/dev/null; then
    PKG_MANAGER="pacman"
  else
    echo "No supported package manager found (brew, apt-get, pacman). Please install zsh manually." >&2
    exit 1
  fi
  echo "Installing zsh using $PKG_MANAGER"
  case "$PKG_MANAGER" in
    brew)
      brew install zsh
      ;;
    apt-get)
      sudo apt-get update
      sudo apt-get install -y zsh
      ;;
    pacman)
      sudo pacman -Sy --noconfirm zsh
      ;;
  esac
fi

# Verify installation
if ! command -v zsh &>/dev/null; then
  echo "zsh installation failed." >&2
  exit 1
fi

# 1b) xbonsai.sh needs bash >= 4 and GNU getopt. macOS ships bash 3.2 and BSD getopt,
# so without these the bonsai bails out with a version error on every shell start.
if [ "$OS" = osx ]; then
  brew install bash gnu-getopt || warn "couldn't install bash/gnu-getopt — the bonsai may not run"
fi

# 2) Set as default shell if not already
#ZSH_PATH=$(command -v zsh)
#if [ "$SHELL" != "$ZSH_PATH" ]; then
#  echo "Setting zsh as default shell: $ZSH_PATH"
#  chsh -s "$ZSH_PATH"
#fi

# 3) Install Oh My Zsh (no .zshrc overwrite). Guard on the entrypoint rather than the
# directory: a run that died mid-download used to leave a husk that every later run
# skipped, leaving the shell permanently broken. Extract to a temp dir and only
# publish on success so a failure leaves nothing behind.
if [ ! -f "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]; then
  echo "Installing Oh My Zsh"
  omz_tmp="$(mktemp -d)"
  if git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$omz_tmp/omz" &>/dev/null \
    || { mkdir -p "$omz_tmp/omz" \
         && curl -fsSL https://codeload.github.com/ohmyzsh/ohmyzsh/tar.gz/master \
            | tar -xz --strip-components=1 -C "$omz_tmp/omz"; }; then
    # Keep any custom plugins/themes from a previous half-install.
    if [ -d "$HOME/.oh-my-zsh/custom" ]; then
      rm -rf "$omz_tmp/omz/custom"
      mv "$HOME/.oh-my-zsh/custom" "$omz_tmp/omz/custom"
    fi
    rm -rf "$HOME/.oh-my-zsh"
    mv "$omz_tmp/omz" "$HOME/.oh-my-zsh"
  else
    rm -rf "$omz_tmp"
    echo "Oh My Zsh install failed" >&2
    exit 1
  fi
  rm -rf "$omz_tmp"
fi

# Older versions of this script wrote a DISABLE_UPDATE flag that Oh My Zsh never read.
# .zshrc now sets `zstyle ':omz:update' mode auto` instead.
rm -f "$HOME/.oh-my-zsh/custom/disable-update.zsh"

# 4) Install plugins. git, docker and asdf ship with Oh My Zsh — .zshrc lists them,
# but there is nothing to download, and creating empty dirs for them just left litter.
ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"
# Parallel arrays rather than an associative array, to stay compatible with the
# bash 3.2 that macOS ships.
PLUGIN_NAMES=(zsh-autosuggestions zsh-completions zsh-history-substring-search zsh-syntax-highlighting)
PLUGIN_REPOS=(zsh-users/zsh-autosuggestions zsh-users/zsh-completions zsh-users/zsh-history-substring-search zsh-users/zsh-syntax-highlighting)

mkdir -p "$ZSH_CUSTOM/plugins"
for i in "${!PLUGIN_NAMES[@]}"; do
  name="${PLUGIN_NAMES[$i]}"
  repo="${PLUGIN_REPOS[$i]}"
  dest="$ZSH_CUSTOM/plugins/$name"
  # Test for the plugin entrypoint, not just the directory, so a partial install heals.
  if [ -f "$dest/$name.plugin.zsh" ] || [ -f "$dest/$name.zsh" ]; then
    continue
  fi
  echo "Installing plugin $name"
  tmp="$(mktemp -d)"
  if curl -fsSL "https://codeload.github.com/${repo}/tar.gz/master" \
     | tar -xz --strip-components=1 -C "$tmp"; then
    rm -rf "$dest"
    mv "$tmp" "$dest"
    chmod 755 "$dest"
  else
    rm -rf "$tmp"
    warn "couldn't download plugin $name, skipping"
  fi
done

# Clear out what older versions of this script left here: empty git/docker dirs and
# a copy of the asdf Go source that Oh My Zsh can't load as a plugin.
for stale in git docker asdf; do
  d="$ZSH_CUSTOM/plugins/$stale"
  if [ -d "$d" ] && [ ! -f "$d/$stale.plugin.zsh" ]; then
    rm -rf "$d"
  fi
done

# 5) Install Oh My Posh, unless the system already provides it (NixOS declares it)
if command -v oh-my-posh &>/dev/null && [ "$(command -v oh-my-posh)" != "$HOME/.local/bin/oh-my-posh" ]; then
  echo "Oh My Posh is already installed: $(command -v oh-my-posh)"
elif [ "$OS" = "osx" ]; then
  echo "Installing Oh My Posh"
  brew install oh-my-posh
else
  echo "Installing Oh My Posh"
  # Linux via official install script, pinned to a directory we know is on PATH.
  mkdir -p "$HOME/.local/bin"
  (curl -fsSL https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin")
fi

export PATH="$HOME/.local/bin:$PATH"

# 6) Verify oh-my-posh
if ! command -v oh-my-posh &>/dev/null; then
  echo "oh-my-posh command not found in PATH." >&2
  exit 1
fi

# 7) Install Hermit Nerd Font. Nerd Fonts ships it under the name "Hurmit".
# Purely cosmetic, so a failure here must never abort the rest of the setup.
echo "Installing Hurmit (Hermit) Nerd Font"
if [ "$OS" = "osx" ]; then
  brew install --cask font-hurmit-nerd-font || warn "font install failed, continuing"
else
  oh-my-posh font install Hurmit || warn "font install failed, continuing"
fi

# 7b) Point the terminal at the font it just installed. Only Terminal.app is done
# automatically: it is scriptable and applies the change live. Everything else keeps
# its font in its own config, so just name the font rather than guess at their files.
if [ "$OS" = "osx" ]; then
  hurmit_installed=""
  for d in "$HOME/Library/Fonts" /Library/Fonts; do
    [ -f "$d/HurmitNerdFontMono-Regular.otf" ] && hurmit_installed=1
  done
  if [ -z "$hurmit_installed" ]; then
    : # font didn't install, nothing to point at
  elif [ "${TERM_PROGRAM:-}" = "Apple_Terminal" ]; then
    profile="$(defaults read com.apple.Terminal "Default Window Settings" 2>/dev/null || echo Basic)"
    echo "Setting Terminal.app profile '$profile' to Hurmit Nerd Font Mono"
    # HurmitNFM is the PostScript name of the Mono variant. Size is left alone.
    osascript - "$profile" <<'APPLESCRIPT' || \
      warn "couldn't set the font automatically — set '$profile' to Hurmit Nerd Font Mono in Terminal > Settings > Profiles > Text"
on run argv
  tell application "Terminal"
    set font name of settings set (item 1 of argv) to "HurmitNFM"
  end tell
end run
APPLESCRIPT
  else
    echo "Set your terminal's font to 'Hurmit Nerd Font Mono' to get the prompt glyphs."
  fi
fi

# 8) Install xbonsai and link the config
mkdir -p "$HOME/.local/bin"
install -m 0755 "$SCRIPT_DIR/xbonsai.sh" "$HOME/.local/bin/xbonsai.sh"

echo "Linking dotfiles"
if [ -e "$HOME/.zshrc" ] && [ ! -L "$HOME/.zshrc" ]; then
  backup="$HOME/.zshrc.pre-mojibake.$(date +%Y%m%d%H%M%S)"
  echo "Backing up your existing .zshrc to $backup"
  mv "$HOME/.zshrc" "$backup"
fi
ln -sfn "$SCRIPT_DIR/.zshrc" "$HOME/.zshrc"

mkdir -p "$HOME/.oh-my-posh/themes"
ln -sfn "$SCRIPT_DIR/mojibake.omp.json" "$HOME/.oh-my-posh/themes/mojibake.omp.json"

# 9) Start zsh
echo "Done."
exec zsh -l
