# shellcheck shell=bash
# Installs the pinned lazygit release, checksum-verified.

LAZYGIT_VERSION="0.68.0"
LAZYGIT_SHA256="a6d8b2b1e193f5a51cd69d7f33009d38842e57740a38099deb0a2865cd7c58a4"

lazygit_dir="$(ctxbox_make_temp_dir)"
lazygit_archive="$lazygit_dir/lazygit.tar.gz"
ctxbox_download \
	"https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_linux_x86_64.tar.gz" \
	"$lazygit_archive"
ctxbox_verify_sha256 "$lazygit_archive" "$LAZYGIT_SHA256"
tar -xzf "$lazygit_archive" -C "$lazygit_dir" lazygit

# NOTE: This script requires passwordless sudo for installing to /usr/local/bin.
if ! sudo -n true 2>/dev/null; then
  echo "Error: This script requires passwordless sudo to install lazygit to /usr/local/bin."
  echo "Please configure passwordless sudo or install manually:"
  echo "  sudo install -m 0755 \"$lazygit_dir/lazygit\" /usr/local/bin/lazygit"
  exit 1
fi

sudo install -m 0755 "$lazygit_dir/lazygit" /usr/local/bin/lazygit
