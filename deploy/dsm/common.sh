#!/bin/sh

BASE_DIR="${FANCONTROL_BASE_DIR:-/volume1/docker/fancontrolserver}"
SERVER_BIN="$BASE_DIR/fancontrolserver"
RUN_DIR="$BASE_DIR/run"
VAR_DIR="$BASE_DIR/var"
ETC_DIR="$BASE_DIR/etc"
PID_FILE="$RUN_DIR/fancontrolserver.pid"
SUPERVISOR_PID_FILE="$RUN_DIR/supervisor.pid"
CONSOLE_LOG="$VAR_DIR/console.log"
SAFETY_LOG="$VAR_DIR/safety.log"
EXPECTED_CHIP="${FANCONTROL_ALLOWED_CHIP:-it8772}"
EXPECTED_PWM_INDEX="${FANCONTROL_ALLOWED_PWM_INDEX:-3}"
EXPECTED_BIND="${service_bind:-192.168.8.128}"
EXPECTED_PORT="${service_port:-19527}"

PATH=/usr/syno/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

log_safety() {
    mkdir -p "$VAR_DIR" 2>/dev/null
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$SAFETY_LOG"
}

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        printf '%s\n' "ERROR: must run as root" >&2
        return 1
    fi
}

find_hwmon() {
    HWMON_DIR=""
    HWMON_COUNT=0
    for namefile in /sys/class/hwmon/hwmon*/name; do
        [ -r "$namefile" ] || continue
        chip="$(cat "$namefile" 2>/dev/null)"
        if [ "$chip" = "$EXPECTED_CHIP" ]; then
            HWMON_DIR="${namefile%/name}"
            HWMON_COUNT=$((HWMON_COUNT + 1))
        fi
    done
    [ "$HWMON_COUNT" -eq 1 ]
}

validate_target_files() {
    find_hwmon || {
        printf '%s\n' "ERROR: expected exactly one $EXPECTED_CHIP hwmon, found $HWMON_COUNT" >&2
        return 1
    }
    [ -w "$HWMON_DIR/pwm${EXPECTED_PWM_INDEX}" ] || {
        printf '%s\n' "ERROR: target PWM is not writable: $HWMON_DIR/pwm${EXPECTED_PWM_INDEX}" >&2
        return 1
    }
    [ -w "$HWMON_DIR/pwm${EXPECTED_PWM_INDEX}_enable" ] || {
        printf '%s\n' "ERROR: target PWM enable is not writable: $HWMON_DIR/pwm${EXPECTED_PWM_INDEX}_enable" >&2
        return 1
    }
    [ -r "$HWMON_DIR/fan${EXPECTED_PWM_INDEX}_input" ] || {
        printf '%s\n' "ERROR: target RPM input is missing: $HWMON_DIR/fan${EXPECTED_PWM_INDEX}_input" >&2
        return 1
    }
}

restore_bios_control() {
    if find_hwmon && [ -w "$HWMON_DIR/pwm${EXPECTED_PWM_INDEX}_enable" ]; then
        if printf '0\n' >"$HWMON_DIR/pwm${EXPECTED_PWM_INDEX}_enable"; then
            log_safety "restored BIOS control: $HWMON_DIR/pwm${EXPECTED_PWM_INDEX}_enable=0"
            return 0
        fi
    fi
    log_safety "ERROR: unable to restore BIOS control for $EXPECTED_CHIP pwm$EXPECTED_PWM_INDEX"
    return 1
}

read_pid() {
    [ -r "$PID_FILE" ] || return 1
    pid="$(sed -n '1p' "$PID_FILE" 2>/dev/null | tr -cd '0-9')"
    [ -n "$pid" ] || return 1
    printf '%s\n' "$pid"
}

process_matches() {
    check_pid="$1"
    [ -n "$check_pid" ] || return 1
    [ -d "/proc/$check_pid" ] || return 1
    exe="$(readlink "/proc/$check_pid/exe" 2>/dev/null)"
    [ "$exe" = "$SERVER_BIN" ]
}

fancontrol_conflict() {
    if pidof fancontrol >/dev/null 2>&1; then
        printf '%s\n' "ERROR: system fancontrol process is running" >&2
        return 0
    fi
    if [ -r /etc/fancontrol ] &&
       grep -Eq "(^|[[:space:]/])pwm${EXPECTED_PWM_INDEX}([=[:space:]]|$)" /etc/fancontrol; then
        printf '%s\n' "ERROR: /etc/fancontrol contains pwm$EXPECTED_PWM_INDEX" >&2
        return 0
    fi
    return 1
}

export_runtime_env() {
    TRIM_PKGETC="$ETC_DIR"
    TRIM_PKGVAR="$VAR_DIR"
    SMARTCTL_PATH="${SMARTCTL_PATH:-/bin/smartctl}"
    HDPARM_PATH="${HDPARM_PATH:-/bin/hdparm}"
    NVME_PATH="${NVME_PATH:-/sbin/nvme}"
    SYNONVME_PATH="${SYNONVME_PATH:-/usr/syno/bin/synonvme}"
    SYNODISK_PATH="${SYNODISK_PATH:-/usr/syno/bin/synodisk}"
    service_bind="$EXPECTED_BIND"
    service_port="$EXPECTED_PORT"
    FANCONTROL_ALLOWED_CHIP="$EXPECTED_CHIP"
    FANCONTROL_ALLOWED_PWM_INDEX="$EXPECTED_PWM_INDEX"
    export TRIM_PKGETC TRIM_PKGVAR SMARTCTL_PATH HDPARM_PATH
    export NVME_PATH SYNONVME_PATH SYNODISK_PATH
    export service_bind service_port
    export FANCONTROL_ALLOWED_CHIP FANCONTROL_ALLOWED_PWM_INDEX
}
