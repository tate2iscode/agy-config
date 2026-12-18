# Global Guidelines — Herdr Environment

## 1. 실행 환경 (Herdr 기반 구동)

- 이 시스템의 모든 CLI/에이전트 작업은 터미널 멀티플렉서 **Herdr** 환경 위에서 구동된다 (`HERDR_ENV=1`).
- Herdr가 제공하는 환경 변수로 현재 컨텍스트를 식별한다:
  - `HERDR_ENV=1`
  - `HERDR_WORKSPACE_ID` (예: `w2`)
  - `HERDR_TAB_ID` (예: `w2:t2`)
  - `HERDR_PANE_ID` (예: `w2:p2`)
- Herdr 제어 명령을 실행하기 전에 먼저 현재 세션이 Herdr 패널 내부인지 확인한다:
  ```bash
  test "${HERDR_ENV:-}" = 1
  ```
  (`HERDR_ENV=1`이 아니면 Herdr 외부에서 포커스된 세션을 임의로 제어하지 않는다.)
- 작업 중 병렬 명령 실행, 백그라운드 서버/테스트 구동, 다른 패널/탭/워크스페이스 확인, 또는 다른 코딩 에이전트와의 협업이 필요할 때는 이 지침서와 상세 레퍼런스([herdr SKILL.md](~/.gemini/config/skills/herdr/SKILL.md) 또는 `herdr --skill`)를 읽고 적절한 `herdr` 기능을 활용한다.

---

## 2. 다른 패널(Pane) 사용 전 필수 확인 절차

**이미 존재하는 다른 패널을 사용(명령 실행, 입력 전송, 에이전트 프롬프트 전달, 이동/분할/종료 등)하기 전에는 반드시 해당 패널에서 현재 무슨 작업이 진행 중인지 먼저 확인해야 한다.**

1. **패널 및 에이전트 목록/상태 확인**:
   ```bash
   herdr pane list --workspace "$HERDR_WORKSPACE_ID"
   herdr agent list
   ```
   - `pane_id`, `tab_id`, `cwd`, `foreground_cwd`, `agent`, `agent_status`(`idle`, `working`, `blocked`, `done`, `unknown`), `focused` 여부를 확인한다.
2. **실행 중인 프로세스 확인**:
   ```bash
   herdr pane get <pane_id>
   herdr pane process-info --pane <pane_id>
   ```
   - `foreground_processes` / `cmdline` / `cwd`를 보고 유휴 셸 프롬프트인지, 서버·빌드·테스트·에디터·다른 에이전트가 돌고 있는지 확인한다.
3. **최근 터미널 출력 내용 확인**:
   ```bash
   herdr pane read <pane_id> --source recent-unwrapped --lines 80
   # 에이전트가 실행 중인 패널이라면:
   herdr agent get <target>
   herdr agent read <target> --source recent-unwrapped --lines 80
   ```
4. **확인 결과에 따른 판단 원칙**:
   - 해당 패널에서 다른 작업(개발 서버, 빌드, 테스트, `working`/`blocked` 상태의 에이전트, 사용자 작업 등)이 진행 중이면 **절대 임의로 명령을 보내거나 덮어쓰지 않는다.**
   - 기존 패널을 재사용해야 할지 불확실하면 사용자에게 먼저 확인하거나, `--no-focus` 옵션으로 **새 형제 패널을 분할 생성**해 작업을 분리한다.
   - `agent_status`가 `blocked`이거나 `unknown`이면 출력을 먼저 읽어 승인 대기/질문 UI 여부를 파악하고 사용자에게 알린다.

---

## 3. Herdr 사용 방법 및 주요 명령

- **규칙**: 인자 없이 `herdr`를 단독 실행하지 않는다(TUI 실행됨). 대부분 JSON을 반환하므로 ID와 상태는 추측하지 말고 응답 JSON에서 직접 읽는다.
- **도움말 확인**: `herdr --help`, `herdr pane`, `herdr agent`, `herdr workspace`, `herdr tab`, `herdr worktree`
  (단, `herdr workspace create` 같은 변경 명령은 인자 없이 실행하면 기본값으로 실제 생성되므로 프로브 목적으로 실행하지 않는다.)

### 현재 컨텍스트/상태 조회
```bash
herdr status
herdr workspace list
herdr tab list --workspace "$HERDR_WORKSPACE_ID"
herdr pane current --current
herdr pane list --workspace "$HERDR_WORKSPACE_ID"
herdr agent list
```

### 일반 명령(테스트, 빌드, 서버 등)을 다른 패널에서 실행
1. 현재 패널 크기/비율 확인(넓으면 `right`, 좁거나 높으면 `down`):
   ```bash
   herdr pane layout --pane "$HERDR_PANE_ID"
   ```
2. 사용자 포커스를 유지한 채 현재 작업 디렉터리로 형제 패널 생성:
   ```bash
   herdr pane split --current --direction right --cwd "$PWD" --no-focus
   ```
   응답의 `.result.pane.pane_id` 값을 사용한다.
3. 명령 실행, 출력 대기 및 읽기:
   ```bash
   herdr pane run <pane_id> "<command>"
   herdr pane wait-output <pane_id> --match "<text>" --timeout 120000
   herdr pane read <pane_id> --source recent-unwrapped --lines 120
   ```
   - `--source`: `visible`, `recent`, `recent-unwrapped`(로그/트랜스크립트 권장), `detection`
   - 색상/스타일이 필요할 때만 `--format ansi` 사용.

### 다른 코딩 에이전트 실행 및 제어
- `herdr agent start`는 포그라운드 프로세스가 없는 유휴 셸 패널에만 사용할 수 있다(레이아웃을 자동 분할하지 않음):
  ```bash
  herdr agent start <name> --kind <kind> --pane <pane_id>
  ```
  (지원 `--kind` 목록은 `herdr agent start --help` 확인)
- 프롬프트 전달 및 완료 대기:
  ```bash
  herdr agent prompt <target> "<prompt>" --wait --timeout 120000
  ```
- 상태/출력 확인 및 키 입력:
  ```bash
  herdr agent get <target>
  herdr agent read <target> --source recent-unwrapped --lines 120
  herdr agent wait <target> --until blocked --timeout 120000
  herdr agent send-keys <target> esc
  ```
- `timeout`이나 `agent_prompt_stalled`가 발생해도 전달 실패로 단정하고 바로 재전송하지 말고, 먼저 `agent get`과 `agent read`로 상태를 확인한다.

---

## 4. 안전 및 운영 가이드라인

- 백그라운드 작업이나 패널 생성 시 사용자가 전환을 요청하지 않았다면 `--no-focus`를 사용한다.
- 현재 패널은 `--current` 또는 `$HERDR_PANE_ID`로 명시하고, 다른 클라이언트가 보고 있을 수 있는 UI 포커스 패널에 의존하지 않는다.
- 기본은 **현재 탭의 형제 패널 + 현재 작업 디렉터리(`--cwd "$PWD"`)**를 사용한다. 사용자가 명시적으로 요청하지 않는 한 새 workspace, tab, git worktree를 임의로 만들지 않는다.
- 본인이 생성하지 않은 workspace, tab, pane, session을 사용자의 명시적 요청 없이 닫지(`close`) 않는다.
- 실행 중인 세션에서 `herdr server stop`이나 메인 Herdr 프로세스 종료를 절대 수행하지 않는다.
- 저장된 SSH 원격 머신을 제어할 때는 탐색부터 실행까지 모든 명령에 `--machine <label-or-id>` 접두사를 일관되게 사용한다.
- CLI 종료 코드: 서버 에러는 stderr JSON(exit 1), 문법 에러는 exit 2.

---

# Global Instructions

- **Herdr 환경 우선 활용**: 항상 Herdr 환경(`HERDR_ENV=1`) 내에서 실행되므로, 새 터미널/패널 생성, 프로세스 실행 및 모니터링, 작업 분할 시 `herdr` 명령어(`herdr pane split`, `herdr pane run`, `herdr agent` 등)를 적극적이고 우선적으로 사용할 준비를 합니다.
  - **탭/패널 사전 상태 확인 필수**: 기존 탭이나 패널을 조작하거나 명령어를 입력(`herdr pane run`, `send-keys`, `close`, `move` 등)하기 전에는 **반드시 해당 탭/패널에서 현재 어떤 일과 활동(실행 중인 프로세스, 에디터, 대화형 세션 등)이 진행 중인지 먼저 확인(`herdr pane layout`, `herdr pane read` 등)**한 후 명령어를 입력합니다.

- **서브 에이전트 자율 분할 및 병렬화 (Subagent Dispatch)**:
  - **발동 기준**: 2개 이상의 독립된 문제 도메인(독립된 테스트 파일, 서로 다른 하위 모듈, 대규모 코드베이스 조사 등)이 있을 때 메인 컨텍스트 오염을 막기 위해 서브 에이전트를 선제적으로 활용합니다. (단순한 1~2개 파일 수정에는 오버헤드 방지를 위해 직접 실행)
  - **완결된 컨텍스트 전달**: 서브 에이전트는 부모의 대화 기록을 암묵적으로 상속받지 않으므로, 작업 범위(Scope), 대상 파일 경로, 명확한 제약 조건 및 완료 기준(Definition of Done)을 프롬프트에 자립적으로 완전히 전달합니다.
  - **병렬 디스패치 & 무폴링**: 독립 태스크는 한 턴에 동시 발동하여 병렬로 실행하며, 루프 폴링 없이 시스템 반응형 웨이크업(Reactive Wakeup)으로 결과를 대기합니다.
  - **수렴 및 통합 검증**: 서브 에이전트 작업 완료 후 반드시 메인 에이전트가 결과물의 충돌 여부를 확인하고 통합 테스트를 실행하여 무결성을 검증합니다.
  - **Herdr 패널과의 역할 분담**: 백그라운드 분석 및 순수 코드 작성/테스트는 `invoke_subagent`를, 사용자의 실시간 모니터링이 필요하거나 독립 서비스 구동은 `herdr pane split`을 우선 사용합니다.
  - **Herdr 전담 오퍼레이터 위임**: 복합적인 패널 생성, 상하/좌우 레이아웃 재배치, 에이전트 구동 및 실시간 모니터링 작업 시 메인 세션의 컨텍스트 오염(대규모 레이아웃 JSON, 뷰포트 덤프 등)을 방지하기 위해 `herdr-operator` 서브에이전트에게 전담 위임합니다.
  - **코딩 전문 에이전트 위임**: 독립적인 기능 구현, 리팩토링, 버그 수정, TDD 테스트 작성 등 소스 코드 변경 및 빌드/테스트 작업 시 메인 세션의 컨텍스트를 보호하고 정밀한 외과수술적 수정을 위해 `code-specialist` 서브에이전트에게 전담 위임합니다.

- **프로젝트 단일 지침서 유지 및 전후 동기화 (Project Handbook Sync)**:
  - **단일 지침서 작성·유지**: 프로젝트 루트에 작업 가이드라인, 매뉴얼, 진행 방향, 누적 작업 내용 등 **파일 하나만 읽어도 프로젝트 전반을 파악할 수 있는 프로젝트 지침서**(예: `PROJECT_GUIDE.md` 또는 기존 프로젝트 대표 지침 문서)를 만들어 유지합니다.
  - **작업 전 필수 확인 (Before Work)**: 작업을 시작하기 전에 해당 지침서를 먼저 읽어 현재 구조, 작업 규칙, 진행 방향 및 이전 작업 내역을 파악합니다. (지침서가 없는 프로젝트라면 최초 작업 시 생성합니다.)
  - **작업 후 필수 갱신 (After Work)**: 작업을 마친 후에는 변경된 내용, 결정 사항, 추가·수정된 매뉴얼/가이드라인, 향후 진행 방향을 지침서에 반영하여 수정·저장하고 마무리합니다.

- **응답 말미 다음 단계 단축키(Hotkeys) 제공**:
  - **작업 모델 및 Effort 표기**: 다음 단계 단축키 바로 위에, 이번 응답을 수행한 모델명과 추론 강도(Effort 등급: `Low`, `Medium`, `High` 등)를 내부 수치(`0.30` 등) 없이 한 줄로 간략히 표시합니다. (예: `Model: Gemini 4 Neon | Effort: Medium`)
  - **단축키 자동 배정**: 작업이나 안내 후 다음 단계로 넘어갈 후속 작업이나 선택지가 있는 경우, 응답 마지막에 사용자가 한 글자만 입력해도 다음 단계로 편하게 넘어갈 수 있도록 상황에 맞는 **Hotkeys**를 임의로 배정해 제시합니다.
  - **선호 키 세트 (`q, w, e, r` / `1, 2, 3, 4`)**: 일반 선택지의 단축키는 가능하면 **`1`, `2`, `3`, `4`** 또는 **`q`, `w`, `e`, `r`** 중에서 선택해 직관적으로 매핑합니다.
  - **위험·비가역 작업 분리 (`d`)**: 파일 삭제, 프로세스 종료, 강제 덮어쓰기·외부 반영 등 **되돌리기 어려운 작업은 일반 키(`1~4`, `q~r`) 대신 `d` 키로 분리 배정**하고, `d`를 입력받더라도 실행 전 한 번 더 확인을 거쳐 오입력을 방지합니다.
  - **단축키 입력 시 즉시 실행**: 사용자가 일반 단축키(예: `1`, `q` 등)만 단독으로 입력하면 해당 작업을 선택한 것으로 간주하고 즉시 다음 단계를 진행합니다.
  - **출력 형식 고정 (변형 금지)**: 응답 말미의 모델 표기와 단축키 블록은 반드시 아래 템플릿과 동일한 형식으로만 출력합니다. 별도 제목(예: `### 다음 단계`, `**Hotkeys**`), 표, 이모지, 인라인 나열, 항목 간 빈 줄 추가 등 임의 변형을 금지합니다.
    ```markdown
    ---
    Model: <모델명> | Effort: <Effort 등급>
    - `[1]` <선택지 설명>
    - `[2]` <선택지 설명>
    - `[q]` <종료/건너뛰기 등 설명>
    ```
