#!/bin/sh

BASE_DIR="${FANCONTROL_BASE_DIR:-/volume1/docker/fancontrolserver}"
. "$BASE_DIR/common.sh" || exit 1

require_root || exit 1
app_pid="$(read_pid 2>/dev/null || true)"

if process_matches "$app_pid"; then
    kill -TERM "$app_pid" 2>/dev/null || true
    count=0
    while process_matches "$app_pid" && [ "$count" -lt 15 ]; do
        sleep 1
        count=$((count + 1))
    done
    if process_matches "$app_pid"; then
        log_safety "graceful stop timed out; sending KILL to PID $app_pid"
        kill -KILL "$app_pid" 2>/dev/null || true
        sleep 1
    fi
else
    [ -n "$app_pid" ] && log_safety "removed stale PID file for PID $app_pid"
fi

rm -f "$PID_FILE"
restore_bios_control

supervisor_pid="$(sed -n '1p' "$SUPERVISOR_PID_FILE" 2>/dev/null | tr -cd '0-9')"
if [ -n "$supervisor_pid" ] && kill -0 "$supervisor_pid" 2>/dev/null; then
    count=0
    while kill -0 "$supervisor_pid" 2>/dev/null && [ "$count" -lt 5 ]; do
        sleep 1
        count=$((count + 1))
    done
fi
rm -f "$SUPERVISOR_PID_FILE"
printf '%s\n' "FanControlServer stopped; pwm$EXPECTED_PWM_INDEX returned to BIOS control"
