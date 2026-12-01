#!/bin/sh

BASE_DIR="${FANCONTROL_BASE_DIR:-/volume1/docker/fancontrolserver}"

if [ "$(id -u)" -ne 0 ]; then
    printf '%s\n' "ERROR: must run as root" >&2
    exit 1
fi

if [ -x "$BASE_DIR/stop.sh" ]; then
    "$BASE_DIR/stop.sh"
else
    for namefile in /sys/class/hwmon/hwmon*/name; do
        [ -r "$namefile" ] || continue
        if [ "$(cat "$namefile" 2>/dev/null)" = "it8772" ]; then
            hwmon_dir="${namefile%/name}"
            [ -w "$hwmon_dir/pwm3_enable" ] && printf '0\n' >"$hwmon_dir/pwm3_enable"
        fi
    done
fi

printf '%s\n' "Service stopped and pwm3 returned to BIOS control."
printf '%s\n' "Remove DSM tasks FanControlServer-Start and FanControlServer-Watchdog,"
printf 'then archive or remove %s after copying any required logs/configuration.\n' "$BASE_DIR"
