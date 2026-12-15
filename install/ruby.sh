# shellcheck shell=bash
# Installs rbenv's ruby-build plugin, installs Ruby 3.3.1, and sets it as the global Ruby version.

DEFAULT_RUBY_VERSION="3.3.1"
if ! command -v rbenv >/dev/null 2>&1; then
  echo "Error: rbenv is not installed or not in PATH." >&2
  exit 1
fi
RBENV_ROOT_DIR="$(rbenv root)"
ruby_build_plugin="$RBENV_ROOT_DIR/plugins/ruby-build"

mkdir -p "$RBENV_ROOT_DIR/plugins"
ctxbox_clone_or_skip https://github.com/rbenv/ruby-build.git "$ruby_build_plugin"

if rbenv versions --bare | grep -qx "$DEFAULT_RUBY_VERSION"; then
	printf 'Ruby %s already installed\n' "$DEFAULT_RUBY_VERSION"
else
	rbenv install "$DEFAULT_RUBY_VERSION"
fi

if rbenv versions --bare | grep -qx "$DEFAULT_RUBY_VERSION"; then
	rbenv global "$DEFAULT_RUBY_VERSION"
else
	printf 'Ruby %s was not installed successfully, skipping rbenv global\n' "$DEFAULT_RUBY_VERSION" >&2
fi
