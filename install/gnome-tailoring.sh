#!/usr/bin/env bash
sudo apt install -y dconf-cli gnome-tweak-tool gnome-shell-extension-manager
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
settings_file="$repo_dir/dotfiles/gnome-settings.dconf"
if [[ -f "$settings_file" ]]; then
	dconf load / < "$settings_file"
else
	printf 'GNOME settings file not found; skipping dconf import: %s\n' "$settings_file" >&2
fi
echo "Use Extension Manager to install: Tactile, Blur my Shell, Just Perfection"
