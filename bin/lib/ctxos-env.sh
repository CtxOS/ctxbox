# shellcheck shell=bash
# Shared helpers for ctxos subcommands. Sourced by files in bin/commands/.
#
# Provides ctxos_core(): runs the ctxos-core engine whether it is installed
# (/usr/bin/ctxos-core + /usr/lib/ctxos/core) or running from a repo checkout.

_ctxos_lib_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

ctxos_core_dir() {
    # Print the directory containing the ctxos_core package, or nothing when
    # only the installed /usr/bin/ctxos-core wrapper is available.
    local core_dir
    for core_dir in "$_ctxos_lib_dir/../core" "$_ctxos_lib_dir/../../core"; do
        if [[ -d "$core_dir/ctxos_core" ]]; then
            printf '%s\n' "$core_dir"
            return 0
        fi
    done
    return 1
}

ctxos_core() {
    if command -v ctxos-core >/dev/null 2>&1; then
        ctxos-core "$@"
        return $?
    fi
    local core_dir
    if core_dir="$(ctxos_core_dir)"; then
        PYTHONPATH="$core_dir${PYTHONPATH:+:$PYTHONPATH}" \
            python3 -m ctxos_core "$@"
        return $?
    fi
    printf 'ctxos-core: engine not found (install ctxos or run from a checkout)\n' >&2
    return 127
}

# Best-effort notification to the Quickshell shell; silent no-op when the
# shell or IPC target is unavailable.
ctxos_notify_shell() {
    command -v qs >/dev/null 2>&1 || return 0
    qs ipc call "$@" >/dev/null 2>&1 || true
}
