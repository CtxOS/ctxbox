#!/usr/bin/env bash
set -Eeuo pipefail

trap 'status=$?; printf "ctxbox installation failed at line %s\n" "$LINENO" >&2; exit "$status"' ERR

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd -- "$SCRIPT_DIR"

if [[ ! -r /etc/os-release ]]; then
	printf 'Cannot identify the operating system; expected Ubuntu or an Ubuntu-based distribution.\n' >&2
	exit 1
fi

# shellcheck source=/etc/os-release
source /etc/os-release
if [[ "${ID:-}" != "ubuntu" && " ${ID_LIKE:-} " != *" ubuntu "* ]]; then
	printf 'Unsupported operating system: expected Ubuntu or an Ubuntu-based distribution.\n' >&2
	exit 1
fi

for command_name in apt snap; do
	if ! command -v "$command_name" >/dev/null 2>&1; then
		printf 'Required command not found: %s\n' "$command_name" >&2
		exit 1
	fi
done

sudo -v

source "$SCRIPT_DIR/install/common.sh"
trap ctxbox_cleanup EXIT

# Libraries and infrastructure
sudo apt update -y
sudo apt install -y \
	docker.io docker-buildx \
	build-essential pkg-config autoconf bison rustc cargo clang \
	libssl-dev libreadline-dev zlib1g-dev libyaml-dev libreadline-dev libncurses5-dev libffi-dev libgdbm-dev libjemalloc2 \
	libvips imagemagick libmagickwand-dev mupdf mupdf-tools \
	redis-tools sqlite3 libsqlite3-0 libmysqlclient-dev \
	rbenv apache2-utils

# CLI apps
sudo apt install -y git curl fzf ripgrep bat eza zoxide btop unzip
ctxbox_snap_install code --classic
ctxbox_snap_install zellij --classic

# GUI apps
sudo apt install xournalpp nautilus-dropbox alacritty
ctxbox_snap_install 1password
ctxbox_snap_install spotify
ctxbox_snap_install vlc
ctxbox_snap_install zoom-client
ctxbox_snap_install signal-desktop
ctxbox_snap_install pinta

# Installers
source "$SCRIPT_DIR/install/gnome-tailoring.sh"
source "$SCRIPT_DIR/install/chrome.sh"
source "$SCRIPT_DIR/install/fonts.sh"
source "$SCRIPT_DIR/install/ulauncher.sh"
source "$SCRIPT_DIR/install/neovim.sh"
source "$SCRIPT_DIR/install/lazygit.sh"
source "$SCRIPT_DIR/install/lazydocker.sh"
source "$SCRIPT_DIR/install/ruby.sh"
source "$SCRIPT_DIR/install/nodenv.sh"
source "$SCRIPT_DIR/install/gh.sh"
source "$SCRIPT_DIR/install/docker.sh"

# Authenticate with GitHub and start development containers explicitly after
# installation; those actions require user-specific credentials and settings.