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
