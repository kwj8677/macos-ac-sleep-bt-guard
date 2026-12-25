# macos-ac-sleep-bt-guard

[한국어](README.ko.md) · MIT · v1.0.0 · 2026-12-26

A remote laptop should stay reachable at the charger and be free to sleep
when unplugged. On one setup, the Bluetooth daemon also crashed after wake
during USB device re-enumeration. These independent macOS user-space
workarounds address the policy and the radio separately. Install either or both.

```mermaid
flowchart TD
  P[pmset first line] --> A{Source}
  A -->|AC| C[Disable sleep and maintain caffeinate]
  A -->|Battery| B[Stop managed child and enable sleep]
  A -->|Unknown| S[Skip]
  W[Will sleep] --> T{Battery at entry and after radio read?}
  T -->|No| L[Allow sleep]
  T -->|Yes and On| M[Mark pending and check battery again]
  M -->|Battery| O[Request off and settle]
  M -->|AC or unknown| D[Undo new marker]
  D --> L
  O --> L
  T -->|Off or unreadable| L
  R[Wake or cancellation] --> F[If pending request On and verify up to three times]
```

The root daemon samples every two seconds. On startup and source changes
it sets the global sleep flag. Steady AC only repairs a dead assertion child.
An unknown sample leaves the last policy in place. Polling can miss short
transitions and external pmset edits persist until reapplication.

The GUI agent always approves idle requests. It only requests Off on explicit
battery power. Switching off deliberately disconnects Bluetooth devices.
A power change after dispatch cannot cancel the command. Pending recovery
can turn Bluetooth back on even on AC. Neither guard repairs USB, guarantees
remote connectivity, prevents every crash or forces a particular sleep state.
Real lid-close/S3 and extended repetitions were not tested here.

## Install and check

From the checkout on macOS, record existing settings with
`pmset -g custom` and `pmset -g`. Use trusted root-owned installation paths.
The agent requires compiler tools and a logged-in GUI user. Create two
noninteractive Shortcuts named **Radio Off** and **Radio On** that set the
radio explicitly. Test both locally with another input method available.

```bash
sudo /bin/bash power-mode/install.sh
sudo /usr/local/sbin/power-mode-guard status
BT_OFF='/usr/bin/shortcuts run "Radio Off"' \
BT_ON='/usr/bin/shortcuts run "Radio On"' /bin/bash sleep-bt/install.sh
tail "$HOME/Library/Application Support/sleep-bt-guard/events.log"
```

Look for source, applied policy and a PID on AC. Check battery for
`caffeinate=none`. Expect registration, then skip on AC or an off request
on battery with Bluetooth On, followed by pending=0 after successful wake.

## Remove

```bash
/bin/bash sleep-bt/install.sh uninstall
sudo /usr/local/sbin/power-mode-guard uninstall
```

Re-enable the radio manually if needed. Removal enables sleep globally.
Reapply any earlier custom policy. See [operations](docs/operations.md)
for manual installation, all options, backup recovery, logs and mock tests.
