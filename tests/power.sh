#!/bin/bash
set -eu
tmp=$(mktemp -d "${TMPDIR:-/tmp}/power-mode-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" RUN_DIR="$tmp/run" LOG="$tmp/log" DATA="$tmp"
export PMSET="$tmp/pmset" CAFFEINATE="$tmp/caffeinate" KILL="$tmp/kill"
export SCRIPT_PATH="$tmp/program" PLIST_PATH="$tmp/plist"
cat > "$tmp/pmset" <<'SH'
#!/bin/bash
if [ "$1" = -g ]; then cat "$DATA/input"; else echo "$*" >> "$DATA/actions"; fi
SH
cat > "$tmp/caffeinate" <<'SH'
#!/bin/bash
echo "$$" >> "$DATA/starts"
echo "$0 $*" > "$DATA/live"
SH
cat > "$tmp/ps" <<'SH'
#!/bin/bash
[ "$2" = "$(tail -1 "$DATA/starts")" ] && cat "$DATA/live" 2>/dev/null
SH
cat > "$tmp/kill" <<'SH'
#!/bin/bash
echo "$1" >> "$DATA/stops"
rm "$DATA/live"
SH
cat > "$tmp/launchctl" <<'SH'
#!/bin/bash
echo "$*" >> "$DATA/ctl"
SH
chmod +x "$tmp"/*
run() { /bin/bash power-mode/guard.sh "$@"; }
ready() {
    for i in {1..100}; do
        if [ -s "$tmp/live" ]; then return; fi
        sleep 0.05
    done
    exit 1
}
echo "Now drawing from 'AC Power'" > "$tmp/input"
[ "$(run detect)" = ac ]
echo "Now drawing from 'Battery Power'" > "$tmp/input"
[ "$(run detect)" = battery ]
echo "unknown
Now drawing from 'AC Power'" > "$tmp/input"
[ "$(run detect)" = unknown ]
run once
run apply ac --dry-run
[ ! -e "$RUN_DIR" ] && [ ! -e "$tmp/actions" ] || exit 1
run apply ac
ready
pid=$(cat "$RUN_DIR/pid")
run apply ac
[ "$(cat "$RUN_DIR/pid")" = "$pid" ]
[ "$(cat "$tmp/starts")" = "$pid" ]
[ "$(run status)" = "source=unknown
applied=ac
caffeinate=$pid" ]
run --dry-run apply battery
[ -f "$tmp/live" ]
run apply battery
[ "$(cat "$tmp/stops")" = "$pid" ]
[ "$(cat "$tmp/actions")" = "-a disablesleep 1
-a disablesleep 1
-a disablesleep 0" ]
touch "$SCRIPT_PATH" "$PLIST_PATH" "$RUN_DIR/other"
run uninstall
[ -e "$RUN_DIR/other" ]
[ ! -e "$SCRIPT_PATH" ]
[ ! -e "$PLIST_PATH" ]
[ ! -e "$RUN_DIR/source" ]
grep -qx 'bootout system/local.power-mode-guard' "$tmp/ctl"

# Drive four polls without changing the host clock or touching a real job.
cat > "$tmp/sleep" <<'SH'
#!/bin/bash
echo tick >> "$DATA/ticks"
case "$(wc -l < "$DATA/ticks" | tr -d ' ')" in
    1|3)
        for i in {1..100}; do
            if [ -s "$DATA/live" ]; then break; fi
            /bin/sleep 0.05
        done
        test -s "$DATA/live" || exit 4
        if [ -e "$DATA/two" ]; then
            echo "Now drawing from 'Battery Power'" > "$DATA/input"
        fi ;;
    2) rm "$DATA/live"; touch "$DATA/two" ;;
    *) exit 7 ;;
esac
SH
chmod +x "$tmp/sleep"
echo "Now drawing from 'AC Power'" > "$tmp/input"
: > "$tmp/actions"
: > "$tmp/starts"
rc=0
run daemon || rc=$?
[ "$rc" = 7 ]
[ "$(wc -l < "$tmp/starts" | tr -d ' ')" = 2 ]
[ "$(cat "$tmp/actions")" = "-a disablesleep 1
-a disablesleep 0" ]
[ ! -e "$tmp/live" ]
echo 'power PASS'
