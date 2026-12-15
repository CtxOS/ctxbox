# shellcheck shell=bash
# Installs the CascadiaMono Nerd Font, verifying the archive against a pinned
# SHA256 for the immutable v3.1.1 release asset.

NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/v3.1.1/CascadiaMono.zip"
NERD_FONT_SHA256="dcd25e34bcb63f1d191ec184cad4ddd37674953c42d7cb88baca0b3758bf7157"

font_dir="$(ctxbox_make_temp_dir)"
font_zip="$font_dir/CascadiaMono.zip"
ctxbox_download "$NERD_FONT_URL" "$font_zip"
ctxbox_verify_sha256 "$font_zip" "$NERD_FONT_SHA256"
unzip -q "$font_zip" -d "$font_dir/CascadiaFont"

mkdir -p "$HOME/.local/share/fonts"
cp "$font_dir"/CascadiaFont/*.ttf "$HOME/.local/share/fonts/"
fc-cache -f
