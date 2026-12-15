# shellcheck shell=bash
# Installs Neovim from the stable PPA and installs the LazyVim starter config only if it does not already exist.

sudo add-apt-repository -y ppa:neovim-ppa/stable
sudo apt update
sudo apt install -y neovim

nvim_config_dir="$HOME/.config/nvim"
if [[ -e "$nvim_config_dir" ]]; then
	printf 'Neovim config already exists, skipping LazyVim starter: %s\n' "$nvim_config_dir"
else
	ctxbox_clone_or_skip https://github.com/LazyVim/starter "$nvim_config_dir"
fi
