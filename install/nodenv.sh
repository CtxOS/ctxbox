# shellcheck shell=bash
# Installs nodenv, node-build, and nodenv-aliases, then installs Node 20.11.1.
# If Node installation fails, the script will exit with an error message.

NODENV_DIR="$HOME/.nodenv"

ctxbox_clone_or_skip https://github.com/nodenv/nodenv.git "$NODENV_DIR"

if [ -w /usr/local/bin ]; then
	ln -vs "$NODENV_DIR/bin/nodenv" /usr/local/bin/nodenv
else
	echo "Error: You do not have write permission to /usr/local/bin. Please run this script with sufficient privileges (e.g., using sudo)." >&2
	exit 1
fi

if [[ -f "$NODENV_DIR/src/configure" ]]; then
	(
		cd "$NODENV_DIR" &&
		src/configure &&
		make -C src
	)
fi

NODE_VERSION="20.11.1"
# Check if the specified Node version is already installed
if "$NODENV_DIR/bin/nodenv" versions --bare | grep -qx "$NODE_VERSION"; then
	printf 'Node %s is already installed\n' "$NODE_VERSION"
else
	if ! "$NODENV_DIR/bin/nodenv" install "$NODE_VERSION"; then
		echo "Error: Failed to install Node $NODE_VERSION." >&2
		exit 1
	fi
fi
"$NODENV_DIR/bin/nodenv" global "$NODE_VERSION"
for shim in "$NODENV_DIR"/shims/*; do
	[[ -e "$shim" ]] || continue
	target="/usr/local/bin/$(basename "$shim")"
	if [[ -e "$target" ]]; then
		echo "Warning: $target already exists. Skipping symlink for $(basename "$shim")." >&2
	else
		sudo ln -vs "$shim" "$target"
	fi
done
