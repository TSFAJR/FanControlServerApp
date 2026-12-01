#!/bin/sh

BASE_DIR="${FANCONTROL_BASE_DIR:-/volume1/docker/fancontrolserver}"
. "$BASE_DIR/common.sh" || exit 1

app_pid="$(read_pid 2>/dev/null || true)"
if process_matches "$app_pid"; then
    printf 'application: running\npid: %s\n' "$app_pid"
else
    printf 'application: stopped\npid: -\n'
fi

if grep -q '^it87 ' /proc/modules 2>/dev/null; then
    printf '%s\n' "it87 module: loaded"
else
    printf '%s\n' "it87 module: not loaded"
fi

if find_hwmon; then
    printf 'hwmon: %s (%s)\n' "$HWMON_DIR" "$EXPECTED_CHIP"
    printf 'pwm%s_enable: %s\n' "$EXPECTED_PWM_INDEX" "$(cat "$HWMON_DIR/pwm${EXPECTED_PWM_INDEX}_enable" 2>/dev/null)"
    printf 'pwm%s: %s\n' "$EXPECTED_PWM_INDEX" "$(cat "$HWMON_DIR/pwm${EXPECTED_PWM_INDEX}" 2>/dev/null)"
    printf 'fan%s RPM: %s\n' "$EXPECTED_PWM_INDEX" "$(cat "$HWMON_DIR/fan${EXPECTED_PWM_INDEX}_input" 2>/dev/null)"
else
    printf 'hwmon: ERROR, expected one %s but found %s\n' "$EXPECTED_CHIP" "$HWMON_COUNT"
fi

if /bin/netstat -lntp 2>/dev/null | grep -q "$EXPECTED_BIND:$EXPECTED_PORT "; then
    printf 'web port: listening on %s:%s\n' "$EXPECTED_BIND" "$EXPECTED_PORT"
else
    printf 'web port: not listening on %s:%s\n' "$EXPECTED_BIND" "$EXPECTED_PORT"
fi

if fancontrol_conflict >/dev/null 2>&1; then
    printf '%s\n' "system fancontrol conflict: detected"
else
    printf '%s\n' "system fancontrol conflict: none"
fi
