# shellcheck shell=bash
# Installs Google Chrome stable, verifying the package against the SHA256
# published in Google's apt repository index.

chrome_index_url="https://dl.google.com/linux/chrome/deb/dists/stable/main/binary-amd64/Packages"
chrome_temp_dir="$(ctxbox_make_temp_dir)"
chrome_index="${chrome_temp_dir}/Packages"
ctxbox_download "$chrome_index_url" "$chrome_index"
# Extracts the Filename and SHA256 fields for the google-chrome-stable package from the Packages index.
chrome_fields="$(awk '
	/^Package: / { in_pkg = ($2 == "google-chrome-stable") }
	in_pkg && /^Filename: / { print "file=" $2 }
	in_pkg && /^SHA256: / { print "sha=" $2 }
	in_pkg && /^$/ { exit }
' "$chrome_index")"

chrome_filename="$(printf '%s\n' "$chrome_fields" | sed -n 's/^file=//p')"
chrome_sha256="$(printf '%s\n' "$chrome_fields" | sed -n 's/^sha=//p')"

if [[ -z "$chrome_filename" || -z "$chrome_sha256" ]]; then
	printf 'Could not resolve google-chrome-stable package from %s\n' "$chrome_index_url" >&2
	exit 1
fi

chrome_deb="${chrome_temp_dir}/$(basename -- "$chrome_filename")"
ctxbox_download "https://dl.google.com/linux/chrome/deb/${chrome_filename}" "$chrome_deb"
ctxbox_verify_sha256 "$chrome_deb" "$chrome_sha256"

# Ensure the script is run with root privileges or use sudo if available
if [[ $EUID -ne 0 ]]; then
	if command -v sudo >/dev/null 2>&1; then
		sudo apt install -y "$chrome_deb"
	else
		printf 'This script requires root privileges. Please run as root or install sudo.\n' >&2
		exit 1
	fi
else
	apt install -y "$chrome_deb"
fi
