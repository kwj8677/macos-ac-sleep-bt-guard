# Operations / 운영 안내

## System job / 전원 데몬

Use the installer as root. For manual installation create /usr/local/sbin,
install power-mode/guard.sh as /usr/local/sbin/power-mode-guard (root:wheel,
755). Substitute that absolute executable for __INSTALL_PATH__ in
power-mode/daemon.plist.in. Save as
/Library/LaunchDaemons/local.power-mode-guard.plist (root:wheel, 644).
Validate with plutil -lint and run
`sudo launchctl bootstrap system /Library/LaunchDaemons/local.power-mode-guard.plist`.
Use only private root-controlled state and log locations.

수동 설치 시 위 경로와 권한으로 스크립트와 설정 파일을 배치하세요.
아래 변수는 데몬의 EnvironmentVariables 사전에 문자열로 넣으세요.
관리 명령에도 같은 값을 지정하세요. 실행 중인 데몬과 수동 적용을 동시에 쓰면
PID 기록이 꼬일 수 있으니 먼저 서비스를 내리세요.

| Variable | Default | Purpose / 용도 |
|---|---|---|
| PMSET | /usr/bin/pmset | power utility / 전원 설정 |
| CAFFEINATE | /usr/bin/caffeinate | idle assertion / 유휴 잠자기 방지 |
| RUN_DIR | /var/run/power-mode-guard | private runtime directory / 실행 기록 |
| PIDFILE | RUN_DIR/pid | managed PID / 관리 대상 |
| STATEFILE | RUN_DIR/source | last applied source / 마지막 적용값 |
| LOG | /var/log/power-mode-guard.log | append log / 누적 로그 |
| INTERVAL | 2 | positive seconds / 조회 주기(초) |
| PS, KILL, LAUNCHCTL | ps, kill, launchctl | test overrides / 시험용 명령 |
| SCRIPT_PATH, PLIST_PATH | system paths above | uninstall targets / 삭제 대상 |

Use absolute paths, with existing parent directories for overrides.
The process command must match the configured absolute path plus -i.
PID reuse by an identical command is possible. Avoid concurrent writers.
Run detect to print ac, battery or unknown. Use once for one detected sample,
apply ac or apply battery to override, daemon to poll, status to inspect
source/applied/caffeinate, uninstall to unload and remove files.
--dry-run anywhere suppresses mutations (daemon still loops).
Unknown leaves even a previous sleep block intact. If stuck, inspect
`sudo tail /var/log/power-mode-guard.log`, `pmset -g assertions` and
`sudo launchctl print system/local.power-mode-guard`. Check the first line
of `pmset -g batt` for the expected English format. Disable the job before
manual correction with `sudo pmset -a disablesleep 0`.

detect는 현재 전원, once는 한 번 적용, apply ac와 apply battery는 강제 적용,
daemon은 반복 실행, status는 현재 전원·마지막 적용값·PID 조회,
uninstall은 서비스 해제와 삭제입니다. --dry-run은 변경을 생략합니다.
전원 판별에 실패하면 잠자기 차단도 유지될 수 있습니다. 이때는 위 명령으로
출력 언어와 실제 잠자기 방지 요청을 확인하세요.

## Session job / 블루투스 에이전트

Run as the GUI user. For manual setup build with the clang line below.
Create a private (700) absolute directory for BT_DIR, copy the binary there
as guard (700), and edit sleep-bt/agent.plist.in. Map __INSTALL_PATH__ to
that executable, __STATE_DIR__ to the directory, __LOG_PATH__ to events.log
inside it, __OFF_COMMAND__ and __ON_COMMAND__ to shell commands. XML-escape
values. Save with mode 600 as
`$HOME/Library/LaunchAgents/local.sleep-bt-guard.plist` and run
`launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/local.sleep-bt-guard.plist"`.
The installer chooses the directory shown in the README log command.
launchd needs literal absolute paths. HOME denotes the current account's
base directory in shell examples. The binary takes no arguments.

로그인한 사용자 권한으로 빌드하세요. 수동 설치 시 실행 파일과 상태 폴더,
로그, 끄기와 켜기 명령을 위 순서대로 채우고 경로는 절대 경로로 쓰세요.
설치 스크립트는 BT_DIR을 자동 지정합니다. 다른 옵션은 설치할 때 환경 변수로
넘기거나 plist의 EnvironmentVariables에서 설정하세요.

| Environment | Default and meaning / 기본값과 역할 |
|---|---|
| BT_OFF, BT_ON | Required shell commands / 필수 끄기·켜기 명령 |
| BT_DIR | Required existing working directory with pending file when recovery is due / 복원 표시 저장 폴더 |
| BT_STATE | /usr/sbin/system_profiler -timeout 3 SPBluetoothDataType |
| BT_QUIET | 1 second after Off / 끈 뒤 대기 |
| BT_DELAY | 2 seconds before first restore / 첫 복원 전 대기 |
| BT_RETRY | 5 seconds after failed verification / 확인 실패 후 대기 |

Delays accept 0–60 whole seconds. Verification waits one additional second.
Use short, bounded commands with absolute executables. A blocking command
can delay acknowledgement until the OS times out. The default query looks
for State: On. If localized or ambiguous, supply a query printing only On
or Off with exit status zero. Check the actual output before relying on it.
Use `launchctl print "gui/$(id -u)/local.sleep-bt-guard"` for registration.
After three unsuccessful attempts pending persists for the next wake.
A crash after marker creation can leave a stale recovery request.

각 대기 시간은 0~60초 정수입니다. 켜기 명령 후에는 별도로 1초를 기다립니다.
조회 결과가 현지화돼 있으면 On 또는 Off 한 줄을 출력하는 명령을 지정하세요.
명령이 멈추면 잠자기 승인이 늦어집니다. 세 번 실패하면 다음 기상 때 다시
시도합니다. 비정상 종료 뒤 표시가 남으면 실제 상태를 확인하고, 에이전트를
내린 뒤 필요할 때만 pending 파일을 지우세요.

## Rollback / 이전 버전 복구

Use README removal first. Installers print backup directories. Copy saved
executables and original plists back with preserved modes to the destinations
above and repeat the corresponding bootstrap. For agent backups the original
files are guard and local.sleep-bt-guard.plist. Logs, backups and pending
are retained for review. If installation stops after bootout, inspect the
printed directory and restore before retrying. Check disk usage periodically.

삭제 후 설치 때 출력된 백업 폴더에서 기존 파일을 권한까지 복원하고 해당
bootstrap 명령을 다시 실행하세요. 로그와 백업, 복원 표시는 직접 확인한 뒤
정리하세요. 로그는 자동으로 순환하지 않습니다.

## Local checks / 로컬 검사

On push, CI runs portable checks on Ubuntu, and you can start the macOS build
manually (Actions → macOS build → Run workflow) because hosted macOS runners may stay queued.

푸시하면 CI가 Ubuntu에서 이식 가능한 검사를 실행하고, GitHub 호스팅 macOS 러너는
대기가 길어질 수 있어 macOS 빌드는 수동으로 실행하세요 (Actions → macOS build → Run workflow).

Run from the repository root. Set TMPDIR to a writable directory outside it.
The last two builds and callback mock require macOS. The mock intercepts
approval and forces AC. It never dispatches a radio action.

```bash
for file in */*.sh; do /bin/bash -n "$file"; done
/bin/bash tests/power.sh
cc -std=c11 -Wall -Wextra -Werror sleep-bt/core.c tests/test_guard_core.c -o "$TMPDIR/core"
"$TMPDIR/core"
python3 tests/publication.py
clang -std=c11 -Wall -Wextra -Werror sleep-bt/{agent,core}.c -framework IOKit -framework CoreFoundation -o "$TMPDIR/guard"
clang -std=c11 -Wall -Wextra -Werror tests/mac.c sleep-bt/core.c -framework IOKit -framework CoreFoundation -o "$TMPDIR/mock"
"$TMPDIR/mock"
```

PRIVATE_NAMES accepts space-separated local deny terms for the scan.
CI also uses the repository owner from GITHUB_REPOSITORY. Pattern checks
can miss identifiers. Review all text before publishing.

TMPDIR은 저장소 밖에 지정하세요. 마지막 두 빌드와 모의 콜백은 맥 전용입니다.
공개 전에는 PRIVATE_NAMES에 제외할 이름을 공백으로 구분해 넣고 직접 검토하세요.
