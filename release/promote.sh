#!/usr/bin/env bash
# promote.sh — promote a built package set into a release channel.
#
# Usage:
#   release/promote.sh <channel> <packages-dir> [options]
#
#   <channel>       dev | edge | rc | stable (see channels.conf)
#   <packages-dir>  Directory of .pkg.tar.zst built for that channel.
#
# Options:
#   --arch ARCH     Package architecture (default: x86_64; aarch64 allowed)
#   --cve           Bypass holdback for packages named in cve-fasttrack.list
#                   (or pass --cve pkg1,pkg2 for an explicit one-off list)
#   --repo-root DIR Mirror repo root (default: release/repo next to this script)
#   --dry-run       Validate and print the plan without copying
#
# Holdback rule: for channels with holdback_days > 0, every package file's
# mtime must be older than the holdback period, unless the package is on the
# CVE fast-track list and --cve is given. This is a *build-age* heuristic —
# real deployments should promote from immutable snapshot tags, not mtimes.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CHANNELS_FILE="$SCRIPT_DIR/channels.conf"
CVE_FILE="$SCRIPT_DIR/cve-fasttrack.list"
REPO_ROOT="$SCRIPT_DIR/repo"
ARCH="x86_64"
CVE_MODE=0
CVE_PKGS=""
DRY_RUN=0

usage() { sed -n '2,24p' "$0"; exit "${1:-0}"; }

positionals=()
while (($#)); do
    case "$1" in
        --arch)     ARCH="${2:?}"; shift 2 ;;
        --cve=*)    CVE_MODE=1; CVE_PKGS="${1#--cve=}"; shift ;;
        --cve)      CVE_MODE=1; CVE_PKGS=""; shift ;;
        --repo-root) REPO_ROOT="${2:?}"; shift 2 ;;
        --dry-run)  DRY_RUN=1; shift ;;
        -h|--help)  usage 0 ;;
        -*) printf 'unknown option: %s\n' "$1" >&2; usage 2 ;;
        *) positionals+=("$1"); shift ;;
    esac
done

CHANNEL="${positionals[0]:-}"
PACKAGES_DIR="${positionals[1]:-}"
[[ -n "$CHANNEL" && -n "$PACKAGES_DIR" ]] || usage 2

[[ -d "$PACKAGES_DIR" ]] || { printf 'packages dir missing: %s\n' "$PACKAGES_DIR" >&2; exit 1; }
shopt -s nullglob
packages=("$PACKAGES_DIR"/*.pkg.tar.zst)
((${#packages[@]})) || { printf 'no .pkg.tar.zst in %s\n' "$PACKAGES_DIR" >&2; exit 1; }

# --- channel lookup ---------------------------------------------------------
holdback="" subdir=""
# shellcheck disable=SC2034  # desc is documentation-only in channels.conf
while IFS='|' read -r name days sub desc; do
    [[ "$name" == "$CHANNEL" && -n "$name" && "$name" != \#* ]] && {
        holdback="$days"; subdir="$sub"; break; }
done < "$CHANNELS_FILE"
[[ -n "$holdback" ]] || { printf 'unknown channel: %s\n' "$CHANNEL" >&2; exit 2; }

# --- CVE fast-track set -----------------------------------------------------
cve_set=""
if (( CVE_MODE )); then
    if [[ -n "$CVE_PKGS" ]]; then
        cve_set=",$CVE_PKGS,"
    elif [[ -f "$CVE_FILE" ]]; then
        cve_set=",$(grep -v '^\s*#' "$CVE_FILE" | grep -v '^\s*$' | paste -sd, -),"
    fi
fi

# --- holdback validation ----------------------------------------------------
now="$(date +%s)"
violations=()
for pkg in "${packages[@]}"; do
    base="$(basename "$pkg" .pkg.tar.zst)"
    # name-version-release-arch -> pkgname is everything before the last
    # three '-' fields (pkgver/pkgrel cannot contain hyphens in Arch).
    name="$(printf '%s' "$base" | sed -E 's/-[^-]+-[^-]+-[^-]+$//')"
    age_days=$(( (now - $(stat -c %Y "$pkg" 2>/dev/null || stat -f %m "$pkg")) / 86400 ))
    if (( holdback > 0 && age_days < holdback )); then
        if [[ "$cve_set" == *",$name,"* ]]; then
            printf 'cve-fasttrack: %s (%s, %dd old) bypasses %dd holdback\n' \
                "$name" "$CHANNEL" "$age_days" "$holdback"
        else
            violations+=("$name (${age_days}d < ${holdback}d holdback)")
        fi
    fi
done

if ((${#violations[@]})); then
    printf 'holdback violations:\n' >&2
    printf '  %s\n' "${violations[@]}" >&2
    printf 'use --cve (with listed packages) or wait for holdback.\n' >&2
    exit 1
fi

# --- promote ----------------------------------------------------------------
target="$REPO_ROOT/$subdir/os/$ARCH"
if (( DRY_RUN )); then
    printf 'dry-run: would copy %d package(s) -> %s\n' "${#packages[@]}" "$target"
    for pkg in "${packages[@]}"; do printf '  %s\n' "$(basename "$pkg")"; done
    exit 0
fi

mkdir -p "$target"
for pkg in "${packages[@]}"; do
    install -m644 "$pkg" "$target/"
done

# Regenerate the pacman repo DB when repo-add is available (pacman-contrib).
if command -v repo-add >/dev/null; then
    repo-add "$target"/*.pkg.tar.zst
    printf 'repo db updated: %s\n' "$target"
else
    printf 'repo-add not found (pacman-contrib) — regenerate with:\n'
    printf '  repo-add %s/*.pkg.tar.zst\n' "$target"
fi

printf 'promoted %d package(s) -> %s (%s)\n' "${#packages[@]}" "$CHANNEL" "$target"
printf 'next: sync release/repo/ to the mirror and sign with ctxos-keyring.\n'
