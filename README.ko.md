# macos-ac-sleep-bt-guard

[English](README.md) · MIT · v1.0.0 · 2026-12-26

노트북에 전원을 꽂아 두면 원격으로 접속할 수 있어야 하고, 들고 나갈 땐
덮개를 닫아 배터리를 아낄 수 있어야 합니다. 한 환경에서는 잠에서 깬 뒤
USB 장치를 다시 인식하는 과정에서 블루투스 데몬이 죽기도 했습니다.
두 문제에 각각 대응하는 macOS 사용자 공간 프로그램입니다. 필요한 것만 설치하세요.

```mermaid
flowchart TD
  P[전원 확인] -->|어댑터| A[잠자기 차단 및 caffeinate 유지]
  P -->|배터리| B[관리 중인 프로세스 종료 및 잠자기 허용]
  P -->|판별 실패| S[기존 설정 유지]
  W[잠자기 직전] --> T{진입 시점과 상태 조회 후 모두 배터리인가?}
  T -->|예, 블루투스 켜짐| M[복원 표시 생성 후 전원 재확인]
  M -->|배터리| O[블루투스 끄고 잠시 대기]
  M -->|그 외| D[방금 만든 표시 삭제]
  T -->|그 외| L[잠자기 허용]
  D --> L
  O --> L
  R[깨거나 잠자기 취소] --> F[표시가 있으면 최대 세 번 켜고 확인]
```

전원 데몬은 2초마다 전원을 확인합니다. 시작하거나 전원이 바뀔 때 전체
전원 설정을 바꿉니다. 어댑터를 계속 쓰는 동안에는 caffeinate가 종료됐을
때만 다시 띄웁니다. 그사이 다른 프로그램이 바꾼 pmset 설정은 다음 적용까지
남습니다. 짧은 전원 전환은 놓칠 수 있습니다.

블루투스 에이전트는 유휴 잠자기 요청을 항상 허용합니다. 전원을 알 수
없거나 어댑터에 연결돼 있으면 끄기를 건너뜁니다. 이미 시작한 명령은
전원을 꽂아도 취소할 수 없습니다. 끌 때 기존 무선 연결은 모두 끊깁니다.
복원 표시가 남아 있으면 어댑터가 연결돼 있어도 다시 켭니다.
USB 문제를 해결하거나 원격 접속과 충돌 방지를 보장하지는 않습니다.
이번 작업에서는 실제 덮개 닫기와 S3 진입, 장시간 반복 동작을 시험하지 않았습니다.

## 설치와 확인

맥에서 저장소 루트로 이동해 `pmset -g custom`과 `pmset -g` 결과를 보관하세요.
데몬 설치 경로는 관리자만 수정할 수 있어야 합니다. 에이전트는 컴파일 도구와
로그인한 사용자의 GUI 세션이 필요합니다. 단축어 앱에서 **Radio Off**와
**Radio On**을 만들어 각각 블루투스를 끄고 켜도록 지정하세요.
유선 입력 장치를 준비하고 확인 창 없이 실행되는지 먼저 확인하세요.

```bash
sudo /bin/bash power-mode/install.sh
sudo /usr/local/sbin/power-mode-guard status
BT_OFF='/usr/bin/shortcuts run "Radio Off"' \
BT_ON='/usr/bin/shortcuts run "Radio On"' /bin/bash sleep-bt/install.sh
tail "$HOME/Library/Application Support/sleep-bt-guard/events.log"
```

어댑터를 꽂으면 상태에 ac와 PID가, 뽑으면 battery와 caffeinate=none이
나오는지 확인하세요. 에이전트 로그에는 등록 후 어댑터 사용 중엔 skip,
배터리에서 블루투스가 켜져 있으면 request off가 찍힙니다.
깨고 나서 복원에 성공하면 pending=0이 나옵니다.

## 삭제

```bash
/bin/bash sleep-bt/install.sh uninstall
sudo /usr/local/sbin/power-mode-guard uninstall
```

필요하면 블루투스를 직접 켜세요. 데몬 삭제 시 전체 전원에서 잠자기를 허용하므로
기존에 따로 설정한 값은 다시 적용하세요. 수동 설치, 환경 변수, 백업 복구,
모의 시험은 [운영 안내](docs/operations.md)를 참고하세요.
