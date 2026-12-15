#!/usr/bin/env bats

setup() {
    CTXOS="$BATS_TEST_DIRNAME/../bin/ctxos"
    export CTXOS_CMD_PATH="$BATS_TEST_DIRNAME/fixtures/cmd"
}

@test "ctxos --help lists discovered commands" {
    run "$CTXOS" help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Commands:"* ]]
    [[ "$output" == *"fixture-cmd"* ]]
}

@test "ctxos resolves command aliases" {
    run "$CTXOS" fx
    [ "$status" -eq 0 ]
    [[ "$output" == *"fixture command ran"* ]]
}

@test "ctxos passes arguments through to commands" {
    run "$CTXOS" fixture-cmd hello world
    [ "$status" -eq 0 ]
    [[ "$output" == *"args: hello world"* ]]
}

@test "ctxos rejects unknown commands" {
    run "$CTXOS" does-not-exist
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown command"* ]]
}

@test "ctxos rejects unknown global flags" {
    run "$CTXOS" --bogus-flag
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown global flag"* ]]
}

@test "global flags are exported to commands" {
    run "$CTXOS" --json --dry-run fixture-cmd
    [ "$status" -eq 0 ]
    [[ "$output" == *"CTXOS_JSON=1"* ]]
    [[ "$output" == *"CTXOS_DRY_RUN=1"* ]]
}

@test "ctxos --version prints version" {
    run "$CTXOS" --version
    [ "$status" -eq 0 ]
    [[ "$output" =~ ^ctxos\ [0-9] ]]
}

@test "ctxos help lists Phase 2 commands" {
    run "$CTXOS" help
    [ "$status" -eq 0 ]
    [[ "$output" == *"power"* ]]
    [[ "$output" == *"sync"* ]]
    [[ "$output" == *"plugin"* ]]
    [[ "$output" == *"install"* ]]
    [[ "$output" == *"reinstall-configs"* ]]
    [[ "$output" == *"factory-reset"* ]]
}

@test "ctxos power sets and reports profile" {
    export CTXOS_CONFIG_DIR="$BATS_TMPDIR/ctxos-config"
    run "$CTXOS" power balanced
    [ "$status" -eq 0 ]
    [[ "$output" == *"power profile set to balanced"* ]]
    grep -q 'mode = "balanced"' "$CTXOS_CONFIG_DIR/local/power.conf"
    run "$CTXOS" power
    [ "$status" -eq 0 ]
    [[ "$output" == *"power profile: balanced"* ]]
}

@test "ctxos power rejects invalid profile" {
    export CTXOS_CONFIG_DIR="$BATS_TMPDIR/ctxos-config"
    run "$CTXOS" power turbo
    [ "$status" -eq 2 ]
    [[ "$output" == *"invalid profile"* ]]
}

@test "ctxos plugin list reports empty lock" {
    export CTXOS_CONFIG_DIR="$BATS_TMPDIR/ctxos-config"
    export CTXOS_PLUGINS_DIR="$BATS_TMPDIR/ctxos-plugins"
    run "$CTXOS" plugin list
    [ "$status" -eq 0 ]
    [[ "$output" == *"no plugins pinned"* ]]
}

@test "ctxos sync reports uninitialized portable dir" {
    export CTXOS_CONFIG_DIR="$BATS_TMPDIR/ctxos-config"
    run "$CTXOS" sync
    [ "$status" -eq 0 ]
    [[ "$output" == *"not a sync repo"* ]]
}

@test "ctxos install profile rejects unknown profile" {
    run "$CTXOS" install profile bogus
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown profile"* ]]
}

@test "ctxos install profile gaming refuses non-x86_64" {
    if [[ "$(uname -m)" == "x86_64" ]]; then
        skip "x86_64 host — arch gate not exercised"
    fi
    run "$CTXOS" install profile gaming
    [ "$status" -eq 1 ]
    [[ "$output" == *"x86_64-only"* ]]
}
