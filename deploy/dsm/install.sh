#!/bin/sh

set -eu

STAGE_DIR="${1:-/tmp/fancontrolserver-stage}"
BASE_DIR="/volume1/docker/fancontrolserver"
BACKUP_ROOT="/volume1/docker/fancontrolserver-backups"
TIMESTAMP="$(date '+%Y%m%d-%H%M%S')"

[ "$(id -u)" -eq 0 ] || {
    printf '%s\n' "ERROR: install.sh must run as root" >&2
    exit 1
}
[ -f "$STAGE_DIR/fancontrolserver" ] && [ -s "$STAGE_DIR/fancontrolserver" ] || {
    printf 'ERROR: staged binary missing or empty: %s\n' "$STAGE_DIR/fancontrolserver" >&2
    exit 1
}

if [ -d "$BASE_DIR" ]; then
    mkdir -p "$BACKUP_ROOT/$TIMESTAMP"
    cp -a "$BASE_DIR/." "$BACKUP_ROOT/$TIMESTAMP/"
fi

mkdir -p "$BASE_DIR/etc" "$BASE_DIR/var/logs" "$BASE_DIR/var/data" "$BASE_DIR/run"
cp "$STAGE_DIR/fancontrolserver" "$BASE_DIR/fancontrolserver"
for file in common.sh start.sh stop.sh status.sh watchdog.sh uninstall.sh; do
    cp "$STAGE_DIR/$file" "$BASE_DIR/$file"
done
[ -r "$STAGE_DIR/build-info.txt" ] && cp "$STAGE_DIR/build-info.txt" "$BASE_DIR/build-info.txt"
chmod 0755 "$BASE_DIR/fancontrolserver" "$BASE_DIR"/*.sh

HWMON_DIR=""
HWMON_COUNT=0
for namefile in /sys/class/hwmon/hwmon*/name; do
    [ -r "$namefile" ] || continue
    if [ "$(cat "$namefile" 2>/dev/null)" = "it8772" ]; then
        HWMON_DIR="${namefile%/name}"
        HWMON_COUNT=$((HWMON_COUNT + 1))
    fi
done
[ "$HWMON_COUNT" -eq 1 ] || {
    printf 'ERROR: expected one it8772 hwmon, found %s\n' "$HWMON_COUNT" >&2
    exit 1
}

DEVICE=""
if [ -L "$HWMON_DIR/device" ]; then
    DEVICE="$(basename "$(readlink "$HWMON_DIR/device")")"
fi
CONFIG="$BASE_DIR/etc/config.json"
if [ -e "$CONFIG" ]; then
    cp -p "$CONFIG" "$CONFIG.preinstall-$TIMESTAMP"
fi

cat >"$CONFIG" <<EOF
{
  "version": 3,
  "fans": [
    {
      "id": "it8772/$DEVICE/pwm3",
      "name": "机箱排风风扇",
      "chip": "it8772",
      "device": "$DEVICE",
      "pwm_index": 3,
      "pwm_path": "$HWMON_DIR/pwm3",
      "rpm_path": "$HWMON_DIR/fan3_input",
      "enable_path": "$HWMON_DIR/pwm3_enable",
      "mode": "curve",
      "source": "disk_max",
      "manual_pwm": 200,
      "curve": [
        {"temp": 0, "pwm": 80},
        {"temp": 35, "pwm": 80},
        {"temp": 40, "pwm": 110},
        {"temp": 45, "pwm": 150},
        {"temp": 49, "pwm": 200}
      ],
      "pwm_deadzone": 5,
      "stop_hysteresis": 3,
      "emergency_temp": 50,
      "fallback_policy": "full_speed"
    }
  ],
  "global": {
    "pwm_deadzone": 5,
    "update_interval_ms": 10000,
    "emergency_temp": 50,
    "stop_behavior": "set",
    "stop_pwm": 255,
    "stop_hysteresis": 3,
    "log_level": "info",
    "source_mode": "simple",
    "sensor_aliases": {},
    "sensor_hidden": [],
    "history_sensors": null,
    "history_fans": null
  }
}
EOF
chmod 0600 "$CONFIG"
printf 'Installed FanControlServer to %s\n' "$BASE_DIR"
