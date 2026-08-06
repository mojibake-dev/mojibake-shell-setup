# mojibake-shell-setup
---
## mojibake.sh

Sets up the following:

---
### .zshrc

- Sources 
    - oh-my-zsh
        - autosuggestions
        - history
        - autocomplete
        - syntax highlighting
    - oh-my-posh theme

---
### My oh-my-posh theme.

- Displays git branch info
- Dispalys venv info
- Replaced prompt char with an Ankh
- Replaced Home char with the mercury(intersex) symbol

---
## Installation

``` sh
mkdir -p ~/Code/mojibake && cd ~/Code/mojibake && \
( git clone https://github.com/mojibake-dev/mojibake-shell-setup.git \
  || git -C mojibake-shell-setup pull --ff-only \
  || { echo "Clone failed—falling back to curl"; \
       curl -fsSL https://codeload.github.com/mojibake-dev/mojibake-shell-setup/tar.gz/main \
         | tar -xz; \
       rm -rf mojibake-shell-setup && mv mojibake-shell-setup-main mojibake-shell-setup; } ) \
&& cd mojibake-shell-setup \
&& chmod +x mojibake.sh \
&& ./mojibake.sh
```

Safe to re-run: it backs up an existing `~/.zshrc`, repairs a half-finished install,
and bootstraps Homebrew itself if the machine doesn't have it yet.

On Terminal.app the profile font is set to Hurmit Nerd Font Mono for you. Other
terminals keep their font in their own config, so set it there to get the glyphs.

