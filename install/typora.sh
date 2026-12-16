#!/usr/bin/env bash
# Installs Typora via snap and applies the ia_typora theme and fonts.
# Standalone helper; not invoked by install.sh.
set -Eeuo pipefail

# shellcheck disable=SC2154  # status is assigned inside the trap itself
trap 'status=$?; printf "typora installation failed at line %s\n" "$LINENO" >&2; exit "$status"' ERR

THEME_REPO="https://github.com/xeondesk/ia_typora"

work_dir="$(mktemp -d "${TMPDIR:-/tmp}/ctxbox-typora.XXXXXX")"
cleanup() {
	rm -rf -- "$work_dir"
}
trap cleanup EXIT

ctxbox_clone_or_skip() {
	local url="$1" destination="$2"
	if [[ -e "$destination" ]]; then
		printf 'Already present, skipping clone: %s\n' "$destination"
		return 0
	fi
	git clone "$url" "$destination"
}

ctxbox_clone_or_skip "$THEME_REPO" "$work_dir/ia_typora"

fonts_dir="$work_dir/ia_typora/fonts"
if [[ -d "$fonts_dir" ]]; then
	mkdir -p "$HOME/.local/share/fonts"
	cp "$fonts_dir"/iAWriterMonoS-* "$HOME/.local/share/fonts/"
	fc-cache -f
else
	printf 'Font directory %s not found. Skipping font installation.\n' "$fonts_dir" >&2
fi

if ! command -v typora >/dev/null 2>&1; then
	sudo snap install typora
fi

# ~/snap/typora/current is a symlink to the active snap revision.
typora_config_dir="$HOME/snap/typora/current/.config/Typora"
mkdir -p "$typora_config_dir/themes"
shopt -s nullglob
css_files=("$work_dir"/ia_typora/ia_typora*.css)
shopt -u nullglob
if ((${#css_files[@]} == 0)); then
	printf 'No ia_typora theme files found in %s\n' "$work_dir/ia_typora" >&2
	exit 1
fi
cp "${css_files[@]}" "$typora_config_dir/themes/"
