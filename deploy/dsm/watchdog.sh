#!/bin/sh

BASE_DIR="${FANCONTROL_BASE_DIR:-/volume1/docker/fancontrolserver}"
. "$BASE_DIR/common.sh" || exit 1

require_root || exit 1

if [ "${1:-}" = "--supervise" ]; then
    export_runtime_env
    "$SERVER_BIN" &
    app_pid=$!
    printf '%s\n' "$app_pid" >"$PID_FILE"
    log_safety "supervisor started application PID $app_pid"
    wait "$app_pid"
    exit_status=$?
    rm -f "$PID_FILE"
    restore_bios_control
    log_safety "application PID $app_pid exited with status $exit_status"
    exit "$exit_status"
fi

app_pid="$(read_pid 2>/dev/null || true)"
if process_matches "$app_pid"; then
    exit 0
fi

rm -f "$PID_FILE"
if restore_bios_control; then
    log_safety "watchdog handled missing application process"
    exit 0
fi
exit 1
