# shellcheck shell=bash
# Installs the pinned lazydocker release, checksum-verified.

LAZYDOCKER_VERSION="0.25.2"
LAZYDOCKER_SHA256="0d9dbfc26068b218e7ed84b104748cadc6e3cf733c0afd35465306fb39b9523c"

lazydocker_dir="$(ctxbox_make_temp_dir)"
lazydocker_archive="$lazydocker_dir/lazydocker.tar.gz"
ctxbox_download \
	"https://github.com/jesseduffield/lazydocker/releases/download/v${LAZYDOCKER_VERSION}/lazydocker_${LAZYDOCKER_VERSION}_Linux_x86_64.tar.gz" \
	"$lazydocker_archive"
ctxbox_verify_sha256 "$lazydocker_archive" "$LAZYDOCKER_SHA256"
tar -xzf "$lazydocker_archive" -C "$lazydocker_dir" lazydocker
sudo install -m 0755 "$lazydocker_dir/lazydocker" /usr/local/bin/lazydocker
