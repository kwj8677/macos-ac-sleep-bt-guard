#!/bin/bash
set -eu
cd "$(dirname "$0")"
bin=/usr/local/sbin/power-mode-guard
plist=/Library/LaunchDaemons/local.power-mode-guard.plist
backup=$(mktemp -d /var/root/power-mode.XXXXXX)
echo "Backup $backup"
sed "s|__INSTALL_PATH__|$bin|g" daemon.plist.in > "$backup/new.plist"
plutil -lint "$backup/new.plist"
for path in "$bin" "$plist"; do
    if [ -e "$path" ]; then cp -p "$path" "$backup/"; fi
done
if launchctl print system/local.power-mode-guard >/dev/null 2>&1; then
    launchctl bootout system/local.power-mode-guard
fi
mkdir -p /usr/local/sbin
install -o root -g wheel -m 755 guard.sh "$bin"
install -o root -g wheel -m 644 "$backup/new.plist" "$plist"
launchctl bootstrap system "$plist"
