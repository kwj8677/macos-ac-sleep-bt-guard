#!/bin/bash
set -eu
umask 077
PMSET=${PMSET:-/usr/bin/pmset}
CAFFEINATE=${CAFFEINATE:-/usr/bin/caffeinate}
RUN_DIR=${RUN_DIR:-/var/run/power-mode-guard}
LOG=${LOG:-/var/log/power-mode-guard.log}
STATEFILE=${STATEFILE:-$RUN_DIR/source}
PIDFILE=${PIDFILE:-$RUN_DIR/pid}
INTERVAL=${INTERVAL:-2}
SCRIPT_PATH=${SCRIPT_PATH:-/usr/local/sbin/power-mode-guard}
PLIST_PATH=${PLIST_PATH:-/Library/LaunchDaemons/local.power-mode-guard.plist}
dry=0
args=()
for arg in "$@"; do
    if [ "$arg" = --dry-run ]; then dry=1; else args+=("$arg"); fi
done
set -- "${args[@]+"${args[@]}"}"

detect() {
    first=$("$PMSET" -g batt 2>/dev/null | head -1)
    case "$first" in
        "Now drawing from 'AC Power'"*) echo ac ;;
        "Now drawing from 'Battery Power'"*) echo battery ;;
        *) echo unknown ;;
    esac
}
managed() {
    pid=$(cat "$PIDFILE" 2>/dev/null) || return 1
    case "$pid" in ''|0*|1|*[!0-9]*) return 1 ;; esac
    "${PS:-ps}" -p "$pid" -o command= | grep -Fxq "$CAFFEINATE -i"
}
log() {
    echo "$(date) $*" >> "$LOG"
}
ensure_child() {
    if managed; then return; fi
    "$CAFFEINATE" -i </dev/null >/dev/null 2>&1 &
    echo "$!" > "$PIDFILE"
    log "started $!"
}
stop_child() {
    if managed; then "${KILL:-kill}" "$pid"; fi
    rm -f "$PIDFILE"
}
apply() {
    case "$1" in ac|battery) ;; unknown) return ;; *) exit 2 ;; esac
    if [ "$dry" = 1 ]; then echo "would apply $1"; return; fi
    mkdir -p "$RUN_DIR"
    if [ "$1" = ac ]; then
        "$PMSET" -a disablesleep 1
        ensure_child
    else
        stop_child
        "$PMSET" -a disablesleep 0
    fi
    echo "$1" > "$STATEFILE"
    log "applied $1"
}
case "${1:-}" in
    detect) detect ;;
    apply) apply "${2:-}" ;;
    once) apply "$(detect)" ;;
    daemon)
        last=
        while :; do
            source=$(detect)
            if [ "$source" != "$last" ]; then
                apply "$source"
                last=$source
            elif [ "$source" = ac ] && [ "$dry" = 0 ]; then
                ensure_child
            fi
            sleep "$INTERVAL"
        done ;;
    status)
        echo "source=$(detect)"
        echo "applied=$(cat "$STATEFILE" 2>/dev/null || echo unknown)"
        if managed; then echo "caffeinate=$pid"; else echo caffeinate=none; fi ;;
    uninstall)
        if [ "$dry" = 1 ]; then echo "would uninstall"; exit; fi
        ctl=${LAUNCHCTL:-launchctl}
        if "$ctl" print system/local.power-mode-guard >/dev/null 2>&1; then
            "$ctl" bootout system/local.power-mode-guard
        fi
        stop_child
        "$PMSET" -a disablesleep 0
        rm -f "$STATEFILE" "$SCRIPT_PATH" "$PLIST_PATH"
        rmdir "$RUN_DIR" 2>/dev/null || : ;;
    *) echo 'usage: guard.sh [--dry-run] daemon|once|apply ac|apply battery|detect|status|uninstall' >&2; exit 2 ;;
esac
