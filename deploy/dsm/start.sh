#!/bin/sh

BASE_DIR="${FANCONTROL_BASE_DIR:-/volume1/docker/fancontrolserver}"
. "$BASE_DIR/common.sh" || exit 1

require_root || exit 1
mkdir -p "$RUN_DIR" "$VAR_DIR" "$ETC_DIR" "$VAR_DIR/logs" "$VAR_DIR/data"

existing_pid="$(read_pid 2>/dev/null || true)"
if process_matches "$existing_pid"; then
    printf 'FanControlServer is already running (PID %s)\n' "$existing_pid"
    exit 0
fi
rm -f "$PID_FILE" "$SUPERVISOR_PID_FILE"

if ! /sbin/modprobe it87; then
    log_safety "ERROR: modprobe it87 failed"
    exit 1
fi
validate_target_files || {
    restore_bios_control
    exit 1
}
if fancontrol_conflict; then
    log_safety "ERROR: refused to start because system fancontrol may control pwm$EXPECTED_PWM_INDEX"
    restore_bios_control
    exit 1
fi
[ -x "$SERVER_BIN" ] || {
    printf 'ERROR: binary missing or not executable: %s\n' "$SERVER_BIN" >&2
    restore_bios_control
    exit 1
}

log_safety "startup baseline: pwm1=$(cat "$HWMON_DIR/pwm1" 2>/dev/null) pwm2=$(cat "$HWMON_DIR/pwm2" 2>/dev/null) pwm3=$(cat "$HWMON_DIR/pwm3" 2>/dev/null)"
export_runtime_env

nohup /bin/sh "$BASE_DIR/watchdog.sh" --supervise >>"$CONSOLE_LOG" 2>&1 </dev/null &
supervisor_pid=$!
printf '%s\n' "$supervisor_pid" >"$SUPERVISOR_PID_FILE"

count=0
while [ "$count" -lt 10 ]; do
    app_pid="$(read_pid 2>/dev/null || true)"
    if process_matches "$app_pid"; then
        printf 'FanControlServer started (PID %s), http://%s:%s/app/FanControlServer/\n' \
            "$app_pid" "$EXPECTED_BIND" "$EXPECTED_PORT"
        exit 0
    fi
    if ! kill -0 "$supervisor_pid" 2>/dev/null; then
        break
    fi
    sleep 1
    count=$((count + 1))
done

log_safety "ERROR: application failed to start"
restore_bios_control
printf '%s\n' "ERROR: FanControlServer failed to start; see $CONSOLE_LOG" >&2
exit 1
