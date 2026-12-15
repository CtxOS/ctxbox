# shellcheck shell=bash
# Shared helpers for the ctxbox installer. Sourced by install.sh before any
# child installer runs, so strict mode and the ERR trap are already active.

CTXBOX_TEMP_DIRS=()

ctxbox_make_temp_dir() {
	local dir
	dir="$(mktemp -d "${TMPDIR:-/tmp}/ctxbox-install.XXXXXX")"
	CTXBOX_TEMP_DIRS+=("$dir")
	printf '%s\n' "$dir"
}

ctxbox_cleanup() {
	local dir
	for dir in ${CTXBOX_TEMP_DIRS[@]+"${CTXBOX_TEMP_DIRS[@]}"}; do
		rm -rf -- "$dir"
	done
	CTXBOX_TEMP_DIRS=()
}

ctxbox_download() {
	# ctxbox_download <url> <destination>
	curl -fL --retry 3 --retry-delay 2 --connect-timeout 15 -o "$2" "$1"
}

ctxbox_verify_sha256() {
	# ctxbox_verify_sha256 <file> <expected-sha256>
	local file="$1" expected="$2" actual
	actual="$(sha256sum -- "$file" | awk '{print $1}')"
	if [[ "$actual" != "$expected" ]]; then
		printf 'Checksum mismatch for %s\n  expected: %s\n  actual:   %s\n' \
			"$file" "$expected" "$actual" >&2
		return 1
	fi
}

ctxbox_snap_install() {
	# ctxbox_snap_install <snap-name> [extra snap install args...]
	local name="$1"
	shift
	if snap list "$name" >/dev/null 2>&1; then
		printf 'Snap already installed, skipping: %s\n' "$name"
		return 0
	fi
	sudo snap install "$@" "$name"
}

ctxbox_clone_or_skip() {
	# ctxbox_clone_or_skip <repository-url> <destination>
	local url="$1" destination="$2"
	if [[ -e "$destination" ]]; then
		printf 'Already present, skipping clone: %s\n' "$destination"
		return 0
	fi
	git clone "$url" "$destination"
}
