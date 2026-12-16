#!/usr/bin/env bash
# build-iso.sh — assemble the archiso profile and build the CtxOS ISO.
#
# Requires an Arch Linux (or archiso-capable) host with mkarchiso:
#   sudo pacman -S archiso
#
# Usage:
#   installer/build-iso.sh [--arch x86_64|aarch64] [--packages DIR] [--output DIR]
#
# --arch ARCH       archiso profile to build: ctxos (x86_64, default) or
#                   ctxos-aarch64 (Tier 3 experimental: Asahi/Snapdragon/
#                   NVIDIA-ARM). The aarch64 profile must be built on an
#                   aarch64 Arch host.
# --packages DIR  Directory containing built ctxos .pkg.tar.zst files.
#                 They are copied into the ISO at /packages so
#                 ctxos-install can install them offline.
set -Eeuo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ISO_ARCH="x86_64"
PACKAGES_DIR=""
OUTPUT_DIR="${CTXOS_ISO_OUT:-$HOME/ctxos-iso}"

while (($#)); do
    case "$1" in
        --arch)      ISO_ARCH="${2:?}"; shift 2 ;;
        --packages) PACKAGES_DIR="${2:?}"; shift 2 ;;
        --output)   OUTPUT_DIR="${2:?}"; shift 2 ;;
        -h|--help)
            sed -n '2,16p' "$0"; exit 0 ;;
        *) printf 'unknown argument: %s\n' "$1" >&2; exit 2 ;;
    esac
done

case "$ISO_ARCH" in
    x86_64)   PROFILE_NAME="ctxos" ;;
    aarch64)  PROFILE_NAME="ctxos-aarch64" ;;
    *) printf 'unsupported --arch: %s (x86_64|aarch64)\n' "$ISO_ARCH" >&2; exit 2 ;;
esac
PROFILE_SRC="$REPO_ROOT/installer/archiso/$PROFILE_NAME"

command -v mkarchiso >/dev/null || {
    printf 'mkarchiso not found — install archiso: sudo pacman -S archiso\n' >&2
    exit 1
}
[[ -f "$PROFILE_SRC/profiledef.sh" ]] || {
    printf 'archiso profile not found: %s\n' "$PROFILE_SRC" >&2; exit 1; }

WORKDIR="$(mktemp -d /tmp/ctxos-iso.XXXXXX)"
trap 'rm -rf "$WORKDIR"' EXIT

PROFILE_DIR="$WORKDIR/ctxos"
cp -a "$PROFILE_SRC" "$PROFILE_DIR"

# Install scripts into the live environment.
mkdir -p "$PROFILE_DIR/airootfs/usr/local/bin"
install -m755 "$REPO_ROOT"/installer/bin/*.sh \
    "$PROFILE_DIR/airootfs/usr/local/bin/" 2>/dev/null || true
# Rename to the documented command name.
for f in "$PROFILE_DIR/airootfs/usr/local/bin/"*.sh; do
    [[ -f "$f" ]] || continue
    mv "$f" "${f%.sh}"
done
chmod +x "$PROFILE_DIR"/airootfs/usr/local/bin/* 2>/dev/null || true

# Optional offline ctxos packages.
if [[ -n "$PACKAGES_DIR" ]]; then
    [[ -d "$PACKAGES_DIR" ]] || { printf 'packages dir missing: %s\n' "$PACKAGES_DIR" >&2; exit 1; }
    mkdir -p "$PROFILE_DIR/airootfs/packages"
    cp -a "$PACKAGES_DIR"/*.pkg.tar.zst "$PROFILE_DIR/airootfs/packages/" 2>/dev/null || \
        printf 'warning: no .pkg.tar.zst files in %s\n' "$PACKAGES_DIR" >&2
fi

mkdir -p "$OUTPUT_DIR"
logfile="$WORKDIR/mkarchiso.log"

printf 'Building CtxOS ISO (log: %s)\n' "$logfile"
mkarchiso -v -w "$WORKDIR/work" -o "$OUTPUT_DIR" "$PROFILE_DIR" >"$logfile" 2>&1 || {
    printf 'mkarchiso failed; see %s\n' "$logfile" >&2
    tail -30 "$logfile" >&2
    exit 1
}

cat <<EOF

ISO ready in: $OUTPUT_DIR

Install on target hardware:
  1. Write the ISO to USB (dd or archiso's iso-write).
  2. Boot, log in as root (no password on live media).
  3. Run: ctxos-install --disk /dev/<disk> --user <name> [--tpm] [--secure-boot]
EOF
