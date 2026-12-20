# 15주차: Hubble (책 15장)

kind 3노드(control-plane 1, worker 2)에서 Hubble 서버, Relay, 드롭과 L7 플로우, 헤더 가림과 Exporter, UI, 메트릭을 확인한다. Hubble 링 버퍼는 노드별이라 실습 Pod 를 `kind-worker` 에 두고 그 노드의 에이전트를 읽는다. 본문은 블로그의 15장 글이고, 본문의 LAB ID 와 아래 표의 ID 가 같다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN 이다. 스크립트가 출력하는 값과 블로그의 "예상"은 책, 문서, 소스에서 읽은 것이고 실행 결과가 아니다.

## 선행 조건

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`common/kind/env.sh` 의 `CILIUM_VERSION`, 책은 v1.18 기준) |
| Kubernetes | kind 노드 이미지 `kindest/node:v1.33.4`(digest 고정), control-plane 1 + worker 2 |
| VM | `cilium-book` (Lima, Apple Silicon). 만드는 방법은 7주차 글과 `vm/cilium-book.yaml` |
| 환경 | B(다중 노드) + D 의 인터넷 접속 부분(클러스터 밖 컨테이너는 없다). 분류는 `INDEX.md` 의 정의 |
| 클러스터 | 이름 `kind`, context `kind-kind` 하나. 다른 주차의 `kind` 클러스터가 있으면 `up.sh` 가 멈춘다 |
| 도구 | VM 안의 `hubble` CLI(v1.20.5, `common/kind/env.sh`), `jq`, `docker`. 에이전트 이미지 안의 `hubble` 은 e1 이 확인한다 |
| 소유자 | `cilium-w15`(`lib-week.sh` 의 `LAB_OWNER`). 객체의 주석 `study-labs.dev/owner` 로 표시한다. 표시 없는 같은 이름의 객체는 덮어쓰거나 지우지 않고 멈춘다 |
| 증적 | VM 의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR` 로 VM 안의 다른 절대 경로를 줄 수 있다 |

### 외부 통신

| 대상 | 무엇을 받거나 보내는가 | 쓰는 스크립트 |
| --- | --- | --- |
| Docker Hub | `nginx:1.29.1`, `curlimages/curl:8.16.0`, `busybox:1.36`(kind 노드가 받음) | e3, e4, e6 |
| `example.com` | client 파드의 HTTP 요청(80) | e4, e5, e8 |
| helm.cilium.io | Cilium 차트(`cilium upgrade --version` 이 받아 오는 것으로 읽었고 CLI 소스는 확인하지 않았다. 복원은 `common/settings.sh` 가 `--repo` 로 지정) | e2, e5, e7, e8, cleanup |
| kind 노드 이미지 | `kindest/node:v1.33.4` | `common/kind/up.sh` |

오프라인이나 제한된 네트워크에서는 끝까지 하지 못한다. 이미지는 digest 로 고정하지 않았고 arm64 지원은 이번에 레지스트리에서 다시 확인하지 않았다.

## 실행 순서 (VM 안, `Cilium/` 에서)

```bash
common/kind/up.sh week15
week15/e1-agent-hubble.sh
week15/e2-relay.sh
week15/e6-book-webshop.sh
week15/e3-drop-json.sh
week15/e4-l7-stages.sh            # 외부 접속 필요. e5, e8 의 선행
week15/e8-book-redact-export.sh   # 끝나면 되돌린다. 에이전트 재시작
UI_HOLD=1 week15/e7-book-ui.sh    # Relay 와 UI 가 남는다
week15/e5-metrics.sh              # 끝나면 메트릭을 되돌린다
week15/cleanup.sh
common/kind/down.sh
```

위 순서가 블로그 본문 순서다. 이전 README 는 e5, e8, e6, e7 순이었고 서로 의존하지 않는 것은 순서를 바꿔도 된다(e5, e8 만 e4 가 먼저여야 한다).

| LAB ID | 스크립트 | 환경 | 쓰기 | 선행 | 본문 절 | 결과 이미지 |
| --- | --- | --- | --- | --- | --- | --- |
| 준비 | `common/kind/up.sh week15` | B | kind 클러스터 `kind` 와 Cilium 1.20.5 설치 | 도커 | 서버 상태 읽기 | 없음 |
| LAB-15-E1 | `e1-agent-hubble.sh` | B | 읽기 전용 | 준비 | Hubble 서버는 이벤트를 어떻게 플로우로 만들어 쌓을까요? | 1/8 |
| LAB-15-E2 | `e2-relay.sh` | B | Helm 값(Relay 켜기, 복구 키 `relay`), `hubble-relay` Deployment. port-forward 는 끝에서 닫는다 | E1 | Relay 는 무엇을 모으고 어떻게 에이전트를 찾을까요? | 2/8 |
| LAB-15-E6 | `e6-book-webshop.sh` | B | 네임스페이스 `webshop`, busybox 대체 앱, Relay 켜기, `deny-all-ingress`(끝나거나 멈출 때 지운다) | 준비 | 출력 한 줄에서 무엇을 읽을까요?(필터) | 3/8 |
| LAB-15-E3 | `e3-drop-json.sh` | B, D | 네임스페이스 `hubble-drop`(끝나거나 멈출 때 지운다), `deny-all-ingress` | 준비 | 드롭 플로우에서 허용 정책 만들기 | 4/8 |
| LAB-15-E4 | `e4-l7-stages.sh` | B, D | 네임스페이스 `hubble-l7`, client 파드, 정책 둘(남긴다) | 준비 | DNS 이름과 HTTP 필드를 보려면 무엇을 켜야 할까요? | 5/8 |
| LAB-15-E8 | `e8-book-redact-export.sh` | B, D | Helm 값(가림과 정적 Exporter, 복구 키 `redact`), 에이전트 재시작 둘, 끝에서 원복 | E4 | 민감한 헤더는 언제 가려질까요? | 6/8 |
| LAB-15-E7 | `e7-book-ui.sh` | B | Helm 값(Relay와 UI, 복구 키 `ui`). 끝나도 남는다 | 준비(볼 플로우는 E6) | UI 는 CLI 와 무엇이 다를까요? | 7/8 |
| LAB-15-E5 | `e5-metrics.sh` | B, D | Helm 값(메트릭, 복구 키 `metrics`), 에이전트 롤아웃, 끝에서 원복 | E4 | 메트릭: 라벨 값이 정해지는 규칙 | 8/8 |
| LAB-15 정리 | `cleanup.sh` | B | 삭제: `hubble-drop`, `hubble-l7`, `webshop`(소유 표시가 있는 것만). Helm 값 원복(redact, metrics, ui, relay) | 마지막 | 실습 정리 | 없음 |
| LAB-15 kind 정리 | `common/kind/down.sh` | B | kind 클러스터 `kind` 삭제(그 안의 모든 것) | 마지막 | 실습 정리 | 없음 |

## 가드와 정리

- `guard.sh`(`lib-week.sh` 가 source)의 `require_env_b` 가 VM 이름과 context(`require_context`), 클러스터 이름 `kind`, `up.sh` 가 적은 생성 기록과 현재 노드 ID, 노드 이름 셋, Cilium 차트 1.20.5 를 확인한다. 어긋나면 실행을 거부한다. 모든 실습 스크립트(E1~E8)가 시작할 때 부른다.
- E5, E8 은 `require_l7_client` 로 e4 가 만든 `hubble-l7` 네임스페이스와 `client` 파드의 소유 표시까지 확인한다. 이름만 같은 다른 객체이면 멈춘다.
- 클러스터 객체는 `owned_apply`, `owned_delete`(`common/ownership.sh`)로 만들고 지운다. 삭제는 UID 와 resourceVersion 을 조건으로 건다. 소유 표시가 없는 같은 이름의 객체는 건드리지 않는다.
- Helm 값 변경은 `lab_change_helm`(복구 키 `relay`, `ui`, `metrics`, `redact`)과 `lab_restore_helm`(`common/settings.sh`)을 쓴다. `cleanup.sh` 는 변경의 역순(redact, metrics, ui, relay)으로 되돌리고, 하나가 실패해도 나머지를 이어서 한 뒤 종료 코드 1로 알린다. 복원은 현재 값이 "변경 전 값"이나 "실습이 적용한 값"일 때만 하고 다른 값이면 보류한다.
- `lib-week.sh` 의 `add_exit` 가 종료 때(중간에 멈출 때 포함) port-forward 를 닫고 e3 의 네임스페이스, e6 의 정책, e5·e8 의 Helm 값을 되돌린다. port-forward 는 이 스크립트가 연 프로세스(`PF` 와 그 자식)만 닫는다. 이 종료 처리는 정적 검사만 했고 실행하지 않았다.
- 되돌리지 않는 것: Exporter 파일 `events.log`(kind 노드 안에 남고 `down.sh` 가 노드와 함께 지우는 것으로 읽힌다. 확인하지 않았다), 블로그의 명령 블록으로 직접 만든 객체(소유 표시가 없어 `cleanup.sh` 가 건너뛴다. 이때는 `common/kind/down.sh` 를 쓴다), 블록으로 연 port-forward(`jobs` 로 확인해 `kill`).
- E7 이 연 Relay 와 UI, E4 의 정책 둘과 `client` 는 `cleanup.sh` 전까지 남는다. 블록과 스크립트를 번갈아 실행하지 않는다.

## 공유 로그 비식별화

Hubble 플로우에는 출발·도착 IP 와 MAC, 노드 이름, Pod 이름·네임스페이스·라벨, DNS 질의 이름, HTTP 메서드·URL·헤더가 들어 있다(`flow.proto` v1.20.5의 `IP`, `ethernet`, `node_name`, `source`, `destination`, `l7` 필드. 2026-12-19 확인, 요약 도구 경유). `record()`(`common/evidence.sh`)는 스크립트의 출력 전부를 `$HOME/cilium-lab-evidence/` 의 파일에 저장하므로 JSON 을 그대로 찍으면 그 값이 증적 로그에 남는다. 그래서 스크립트는 다음처럼 낸다.

| 출력 | 처리 | 정의 |
| --- | --- | --- |
| `hubble observe` 텍스트, 메트릭 줄 | IPv4, IPv6, MAC 처럼 보이는 문자열을 `<ip>`, `<ip6>` 로 바꾼다 | `mask.sh` 의 `mask_text` |
| `-o json` 플로우 | `IP`, `ethernet`, `node_name`, `node_labels`, `uuid`, `time`, `Summary`, DNS 응답 IP 를 지우고, HTTP 헤더 값은 `<masked>`(이미 `HUBBLE_REDACTED` 면 그대로), URL 의 쿼리와 fragment 를 지운다 | `mask.sh` 의 `mask_flows` |
| e1 의 필드 비교 | 값을 내지 않고 필드 이름(`keys`)만 낸다 | e1 |
| e8 의 토큰과 Exporter 파일 | 토큰 값은 찍지 않고 개수만 센다. 파일의 원본 줄은 내지 않고 줄 수만 낸다 | e8 |
| 원본 JSON | 셸 변수에만 두고 출력하지 않는다 | e3, e4, e8 |

- 파드 이름과 DNS 질의 이름은 실습 값(합성 이름, `example.com`)이라 남긴다. 실제 클러스터의 출력을 공유할 때는 이 값도 바꾼다.
- 패턴 기반이라 놓치는 형식이 있을 수 있다. 결과 이미지나 로그를 공유하기 전에 눈으로 한 번 더 본다.
- 블로그의 수동 명령은 `source week15/mask.sh` 로 같은 함수를 쓴다(셸을 새로 열면 다시 한다).
- 마스킹하지 않은 `-o json`, Exporter 파일, `cilium-lab-evidence/` 의 로그, UI 화면 캡처(Pod 이름과 IP 가 보인다)는 공유하지 않는다.
- 토큰은 실행 때 만드는 가짜 값(`dummy-…`)이다. 실제 토큰을 넣지 않는다.

## 책·블로그와 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그도 kind 3노드다. `Connected Nodes` 는 3/3, Relay 의 Max Flows 는 12285 가 기대값이다(4095 x 3, 실행 전) |
| Relay 접속 | 블로그 방식(에이전트 안 hubble)과 책 방식(`cilium hubble port-forward`)을 둘 다 한다. VM 에는 hubble CLI 가 있다 |
| E2 | Relay 를 끄는 것은 `cleanup.sh` 에서 한다 |
| E3, E4 | 이미지 태그 고정(`nginx:1.29.1`, `curlimages/curl:8.16.0`). 고정 `sleep` 대신 가능한 곳은 `kubectl wait` |
| E5 | 복구와 잔여 확인을 스크립트가 끝에서 한다. 9965 는 노드 컨테이너 안에서 읽는다. client 파드의 `ownerReferences` 도 낸다(본문의 "워크로드 없음" 가정을 닫는 값) |
| E6 | 책의 microservices-demo 는 amd64 전용이라 `manifests/webshop-arm64.yaml`(busybox, 서비스 이름·포트·`app` 라벨·호출 방향만 흉내, gRPC 아님)로 대체한다. 결과 이미지 3/8 |
| E7 | `cilium hubble enable --ui` 대신 Helm 값으로 켠다. 책(p47, p318)과 공식 UI 문서가 어긋나는 `enable --ui` 의 동작은 스크립트가 판정하지 않는다(`EXPERIMENTS-TODO.md` X2) |
| E8 | 1.20.5 차트는 책의 값에 없는 `hubble.export.static.enabled=true` 가 있어야 export 설정이 렌더된다(렌더로 확인). 책의 값 블록만으로 켜지는지는 스크립트가 보지 않는다(X1) |
| JSON 출력 | 위 비식별화 절. 블로그가 원본 `-o json` 을 화면에 보이는 곳은 `mask_flows` 를 거치도록 고쳤다 |

이전 번호 체계(원고 `EXPERIMENTS-TODO.md` 2026-12-09판)와의 대응은 그 문서의 표에 있다. 이전 LAB-15-06(헤더 가림)과 07(Exporter 값 블록)은 현행 E8 이 맡고, 08(UI)은 E7 이 맡는다(단 `enable --ui` 동작 판정은 제외).

## 이미지

`nginx:1.29.1`, `curlimages/curl:8.16.0`, `busybox:1.36`(webshop). digest 고정과 arm64 지원 재확인은 하지 않았다.

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1(w15-r01) | `e1-agent-hubble.sh` | hubble status, 최근 플로우, 두 필드 목록 |
| 2(w15-r02) | `e2-relay.sh` | Relay 를 켠 뒤 hubble status 와 list nodes |
| 3(w15-r03) | `e6-book-webshop.sh` | -n 필터와 --label 필터 출력 |
| 4(w15-r04) | `e3-drop-json.sh` | 드롭 텍스트와 마스킹한 JSON |
| 5(w15-r05) | `e4-l7-stages.sh` | 정책 세 단계의 observe 출력 |
| 6(w15-r06) | `e8-book-redact-export.sh` | 가리기 전후의 토큰 개수와 HUBBLE_REDACTED 개수 |
| 7(w15-r07) | `e7-book-ui.sh` | UI 의 webshop 서비스 맵(눈으로 보고 캡처. Pod 이름과 IP 가 보일 수 있다) |
| 8(w15-r08) | `e5-metrics.sh` | 9965 의 두 시계열 |

## 검증 상태

| 항목 | 상태 | 비고 |
| --- | --- | --- |
| E1~E8, cleanup | NOT RUN | VM 과 클러스터에서 실행하지 않았다 |
| 가드의 거부 동작(다른 클러스터, 노드 불일치, 소유 불일치) | NOT RUN | VM 이 필요하다 |
| `add_exit` 종료 처리, Helm 복원 순서 | NOT RUN | 종료 처리 틀은 클러스터 없이 따로 만든 모의 스크립트로 순서와 종료 코드만 시험했다 |
| `mask_flows`, `mask_text` | STATIC ONLY | 합성 JSON 과 합성 텍스트 한 건씩으로 로컬에서 시험했다. 실제 Hubble 출력에서의 동작은 NOT RUN |
| `bash -n` (스크립트 9개, `guard.sh`, `lib-week.sh`, `mask.sh`) | STATIC ONLY | 2026-12-19 통과 |
| 매니페스트 5개, `kind.yaml`, `values.yaml` YAML 파싱 | STATIC ONLY | 2026-12-19 통과(아래 확인). 스키마와 CRD 적용 검사는 하지 않았다 |
| `helm template`, CRD 스키마 대조, 이미지 arm64 조회 | 이전 작성 때(2026-12-12)의 기록 | 이번에 다시 하지 않았다 |
| `shellcheck` | NOT RUN | 개발 Mac 에 설치돼 있지 않았다 |

`EXPECTED` 와 예상 값은 실행 결과가 아니다.
