#!/usr/bin/env bash
# Run from the repository root with bash tests/main_loop_test.sh.
set -u

# Load functions only. Disable external commands before evaluating any code.
script="${1:-maintain_cifs_mount.sh}"
definitions=$(sed -n '/^run_cmd() {$/,/^}$/p; /^parse_args() {$/,/^}$/p; /^main_loop() {$/,/^}$/p' "$script") || exit 1
PATH=/dev/null
source /dev/stdin <<< "$definitions"
for fn in run_cmd parse_args main_loop; do
    declare -F "$fn" >/dev/null || exit 1
done

MOUNT_POINT=/mock
CHECK_INTERVAL=1
log_msg() { printf '%s\n' "$1"; }
is_mounted() { [[ "$mounted" == yes ]]; }
fake_attempt() { echo attempted; return "$result"; }
mount_share() { run_cmd fake_attempt; }
sleep() { echo retry; exit 90; }  # Stop continuous mode at the first delay.

failures=0
check() {
    local label="$1" mounted="$2" result="$3" expected_status="$4" expected_log="$5"
    local RUN_ONCE=false DRY_RUN=false output status
    shift 5
    parse_args "$@"
    output=$(main_loop)
    status=$?
    if [[ "$status" != "$expected_status" || "$output" != "$expected_log" ]]; then
        printf 'FAIL %s (status %s, log %q)\n' "$label" "$status" "$output"
        failures=$((failures + 1))
    else
        printf 'PASS %s\n' "$label"
    fi
}

check failure no 32 32 $'attempted\nERROR: Mount failed.' --once
check dry-run no 32 0 'DRY-RUN: fake_attempt' --once --dry-run
check success no 0 0 $'attempted\nMount succeeded.' --once
check mounted yes 32 0 'Share already mounted at /mock.' --once
check continuous no 32 90 $'attempted\nERROR: Mount failed.\nretry'
exit "$failures"
