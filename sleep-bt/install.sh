#!/bin/bash
set -eu
umask 077
cd "$(dirname "$0")"
dir="$HOME/Library/Application Support/sleep-bt-guard"
plist="$HOME/Library/LaunchAgents/local.sleep-bt-guard.plist"
job="gui/$(id -u)/local.sleep-bt-guard"
if [ "${1:-}" = uninstall ]; then
    if launchctl print "$job" >/dev/null 2>&1; then launchctl bootout "$job"; fi
    rm -f "$plist" "$dir/guard"
    exit
fi
: "${BT_OFF:?set BT_OFF and BT_ON}" "${BT_ON:?set BT_OFF and BT_ON}"
mkdir -p "$dir" "$(dirname "$plist")"
stage=$(mktemp -d "$dir/save.XXXXXX")
echo "Backup $stage"
clang -std=c11 -Wall -Wextra -Werror agent.c core.c -framework IOKit -framework CoreFoundation -o "$stage/new"
# Replace whole placeholder values using the system plist editor.
cp agent.plist.in "$stage/new.plist"
put() { plutil -replace "$1" -string "$2" "$stage/new.plist"; }
put ProgramArguments.0 "$dir/guard"
put StandardErrorPath "$dir/events.log"
put EnvironmentVariables.BT_DIR "$dir"
put EnvironmentVariables.BT_OFF "$BT_OFF"
put EnvironmentVariables.BT_ON "$BT_ON"
for key in BT_STATE BT_DELAY BT_RETRY BT_QUIET; do
    if [ -n "${!key:-}" ]; then
        plutil -insert "EnvironmentVariables.$key" -string "${!key}" "$stage/new.plist"
    fi
done
plutil -lint "$stage/new.plist"
for path in "$dir/guard" "$plist"; do
    if [ -e "$path" ]; then cp -p "$path" "$stage/"; fi
done
if launchctl print "$job" >/dev/null 2>&1; then launchctl bootout "$job"; fi
install -m 700 "$stage/new" "$dir/guard"
install -m 600 "$stage/new.plist" "$plist"
launchctl bootstrap "gui/$(id -u)" "$plist"
