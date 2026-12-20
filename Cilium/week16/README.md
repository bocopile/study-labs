# 16주차: 운영 (책 16장)

kind 3노드(control-plane 1, worker 2)에 Cilium **1.19.11**을 설치하고 **1.20.5로 올렸다가 다시 1.19.11로 되돌리는** 실습입니다. 이어서 1.20.5에서 에이전트 재시작, 메트릭과 진단, L7·DNS·L2·BGP를 읽습니다. 본문은 블로그의 16장 세 편(1편 설치와 업그레이드, 2편 메트릭과 장애 진단, 3편 에이전트가 내려가면 잃는 것)이고, 본문의 LAB ID와 아래 표의 ID가 같습니다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN입니다. 스크립트는 `bash -n` 문법 검사와 매니페스트 YAML 파싱, 합성 입력으로 한 jq·awk·sed 변환 확인만 했고(STATIC ONLY) 본문에 적힌 예상 값은 책, 문서, 소스에서 나온 것이지 실행 결과가 아닙니다.

## 선행 조건과 환경

| 항목 | 값 |
| --- | --- |
| 환경 | B(노드가 여럿인 kind)이면서 E(Cilium 버전을 바꾸는 독립 변경 실험)입니다. 초기화해도 되는 실습 전용 클러스터에서만 합니다. 외부 접속은 차트(`helm.cilium.io`)와 이미지(Docker Hub, `quay.io`)를 받을 때만 씁니다. 분류는 `INDEX.md`의 정의입니다 |
| Cilium | 1.19.11로 설치해 1.20.5로 올렸다가 되돌립니다(`FROM_VERSION`, `TO_VERSION`은 `week16/lib-week.sh`). 책은 v1.18 기준입니다 |
| VM | `cilium-book`(Ubuntu 26.04 arm64). VM을 만드는 방법은 블로그 7주차 1편입니다 |
| 클러스터 | kind 노드 3대(Kubernetes v1.33.4, `week16/kind.yaml`), 클러스터 이름 `kind`, context `kind-kind`. 같은 이름의 클러스터가 있으면 `up.sh`가 멈춥니다. 매니페스트가 노드 이름 `kind-worker`, `kind-worker2`를 고정하므로 `CLUSTER_NAME`을 바꾸면 가드가 거부합니다 |
| 도구 | VM 안의 kind v0.30.0, kubectl v1.33.4, Helm v3.19.0, Cilium CLI v0.20.3, `jq`, `unzip`(`common/kind/env.sh`). 본문이 읽은 Helm 소스는 v3.16.0이고 실습에 설치된 Helm은 v3.19.0입니다. 두 버전의 차이는 비교하지 않았습니다 |
| 커널, 노드 이미지, 아키텍처 | kind 노드는 VM 커널을 함께 씁니다. 커널 버전과 아키텍처, 노드 이미지의 digest는 실행해서 읽은 값이 없어 이 문서에 쓰지 않습니다(`record()`가 각 로그의 첫 줄에 `cilium`, `kernel`, `arch`를 남깁니다). `kind.yaml`의 노드 이미지는 digest로 고정돼 있습니다 |
| 소유자 | `cilium-w16`(`week16/lib-week.sh`의 `LAB_OWNER`). 객체의 주석 `study-labs.dev/owner`로 표시합니다. 표시 없는 같은 이름의 객체는 덮어쓰거나 지우지 않고 멈춥니다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`(`LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있습니다). 저장소와 마운트 안은 거부합니다 |
| 이미지 | `nicolaka/netshoot:v0.14`, `nginx:1.29.1`, `curlimages/curl:8.16.0`. 태그만 고정했고 digest는 고정하지 않았습니다. linux/arm64 지원은 이번에 다시 확인하지 않았습니다 |

## 가드

모든 스크립트(`e2` 제외)가 `week16/lib-week.sh`를 통해 `week16/guard.sh`를 불러옵니다. 가드는 읽기만 합니다.

- `common/kind/lib.sh`의 `require_context`가 VM 이름(`lima-cilium-book`)과 context(`kind-kind`)를 확인합니다.
- `require_cluster`가 `CLUSTER_NAME=kind`, `common/kind/up.sh`가 남긴 생성 기록(노드 Docker ID)과 현재 노드의 일치, 노드 이름 3개를 확인합니다.
- `require_env_b <버전...>`이 설치된 Helm 차트가 인자로 준 버전 중 하나인지, 에이전트 이미지 버전이 차트와 같은지(롤아웃이 끝났는지) 확인합니다. e5는 1.19.11, e6은 1.19.11, e8과 e4, e7, `b-e*`, `c-e1`~`c-e4`는 1.20.5, e1과 e3은 둘 중 하나를 요구하고 어긋나면 멈춥니다.
- `e2`는 렌더만 하므로 `require_vm`만 부릅니다. `cleanup.sh`와 `recover.sh`는 버전이 섞인 클러스터도 다룰 수 있도록 `require_context`와 `require_cluster`만 부릅니다.

## 실행 순서 (cilium-book VM 안, `study-labs/Cilium`)

본문 순서입니다. 번호는 스크립트의 이름이고 실행 순서가 아닙니다.

```bash
# 1편
bash common/kind/down.sh                          # 앞 주차의 kind 가 있으면
CILIUM_VERSION=1.19.11 bash common/kind/up.sh week16
bash week16/e5-from-version.sh
bash week16/e1-release.sh
bash week16/e2-preflight-render.sh
bash week16/e3-probes.sh
bash week16/e6-upgrade.sh                         # 1.19.11 -> 1.20.5
bash week16/e8-rollback.sh                        # 1.20.5 -> 1.19.11, 롤백 전후 CRD 비교
bash week16/e6-upgrade.sh                         # 이후 실습은 1.20.5 에서
bash week16/e4-agent-restart.sh
bash week16/e7-new-pods.sh
bash week16/cleanup.sh
# 2편
bash week16/b-e1-metrics-decl.sh
bash week16/b-e2-listeners.sh
bash week16/b-e3-mapmetrics.sh
# 3편
bash week16/c-e0-precheck.sh
bash week16/c-e1-envoy.sh
bash week16/c-e2-dnsproxy.sh
bash week16/c-e3-l2.sh
bash week16/c-e4-bgp.sh
bash common/kind/down.sh
```

| LAB ID | 스크립트 | 쓰기 | 선행 | 본문 절 |
| --- | --- | --- | --- | --- |
| LAB-16-E1 | `e1-release.sh` | 읽기 전용 | 설치(1.19.11 또는 1.20.5) | 1편 "실습 클러스터를 만들고 설치 값 읽기" |
| LAB-16-E2 | `e2-preflight-render.sh` | 클러스터를 바꾸지 않음(helm 렌더, 외부 접속) | `require_vm` | 1편 "preflight가 만드는 것과 줄이는 것" |
| LAB-16-E3 | `e3-probes.sh` | 네임스페이스 `w16-restart`, Deployment 3, Service 3, CiliumNetworkPolicy 1, 클라이언트 Pod 3 | 설치 | 1편 "업그레이드하면서 요청이 끊기는지 재 보기" |
| LAB-16-E4 | `e4-agent-restart.sh` | 에이전트 DaemonSet 재시작 | E3, 1.20.5 | 1편 "에이전트만 재시작해서 요청 재 보기" |
| LAB-16-E5 | `e5-from-version.sh` | 읽기 전용 | 1.19.11 설치 | 1편 "실습 클러스터를 만들고 설치 값 읽기" |
| LAB-16-E6 | `e6-upgrade.sh` | preflight 객체 생성과 삭제, `helm upgrade`, 변경 전 상태 저장 | E5, E3 | 1편 "업그레이드하면서 요청이 끊기는지 재 보기" |
| LAB-16-E7 | `e7-new-pods.sh` | 에이전트 재시작, Pod 6개 생성과 삭제 | E3, 1.20.5 | 1편 "에이전트가 없을 때 새 Pod는 어떻게 되나요?" |
| LAB-16-E8 | `e8-rollback.sh` | `helm rollback`, 롤백 전후 CRD 스냅샷 비교 | E6 | 1편 "롤백은 무엇을 되돌리나요?" |
| LAB-16B-E1 | `b-e1-metrics-decl.sh` | 읽기 전용 | 1.20.5 | 2편 "이 설치에서 열린 포트 읽기" |
| LAB-16B-E2 | `b-e2-listeners.sh` | 읽기 전용 | 1.20.5 | 같은 절 |
| LAB-16B-E3 | `b-e3-mapmetrics.sh` | 읽기 전용(sysdump를 만들지 않음) | 1.20.5 | 2편 "용량 한계는 어떤 메트릭에서 먼저 보이나요?" |
| LAB-16C-E0 | `c-e0-precheck.sh` | 읽기 전용 | 1.20.5 | 3편 "실습 클러스터 준비" |
| LAB-16C-E1 | `c-e1-envoy.sh` | 읽기 전용 | C-E0 | 3편 "Envoy는 에이전트와 같이 내려가나요?" |
| LAB-16C-E2 | `c-e2-dnsproxy.sh` | 읽기 전용 | C-E0 | 3편 "DNS 프록시가 멈췄다 돌아오면 규칙은 어디서 복원되나요?" |
| LAB-16C-E3 | `c-e3-l2.sh` | 읽기 전용 | C-E0 | 3편 "L2 announcer는 에이전트가 내려가도 ARP에 응답하나요?" |
| LAB-16C-E4 | `c-e4-bgp.sh` | 읽기 전용 | C-E0 | 3편 "에이전트가 종료될 때 BGP 세션은 어떻게 닫히나요?" |
| 정리 | `cleanup.sh` | 삭제: 소유 표시와 UID가 맞는 `w16-restart`와 preflight 객체 | 1편 끝 | 1편 "정리" |
| 복구 | `recover.sh` | `helm upgrade --reset-values`로 변경 전 차트와 값 복원(기록이 있을 때) | e6을 실행한 뒤 | 1편 "롤백은 무엇을 되돌리나요?" |
| 보조 | `mask.sh`, `scan-sysdump.sh` | 로컬 변환과 점검만 | 없음 | 1편, 2편의 공유 전 비식별화 |
| kind 정리 | `common/kind/down.sh` | kind 클러스터 삭제 | 3편 끝 | 3편 "정리" |

## 변경 전 상태 저장과 복구 경로

업그레이드와 롤백은 클러스터의 버전을 바꾸므로 e6이 시작하기 전에 상태를 남기고, 실패하면 복구 명령을 알려 줍니다.

| 저장하는 것 | 어디에 | 누가 |
| --- | --- | --- |
| Helm 변경 전 차트 버전과 값, 변경 직후의 값 | 상태 폴더 `~/.local/state/cilium-lab/<클러스터 UID>/cilium-w16/helm-upgrade.json` | `lab_change_helm`(e6) |
| 변경 전 `helm get values` 파일 | 같은 폴더 `values-before-upgrade.yaml` | e6 |
| 변경 전 `helm history`(리비전, 차트, 상태, 시각) | 같은 폴더 `history-before-upgrade.json` | e6 |
| 변경 전, 업그레이드 직후, 롤백 직전, 롤백 직후의 Cilium CRD 스냅샷(이름, 스키마 버전 레이블, 버전 목록, 스키마 해시) | 같은 폴더 `crd-*.tsv` | e6, e8 |

상태 폴더는 저장소 밖이고 권한이 700입니다. 값 파일에는 설치 값이 있으므로 공유하지 않습니다.

복구는 앞의 것이 안 될 때만 다음으로 갑니다.

1. `helm rollback cilium <변경 전 리비전> -n kube-system`(e6이 실패하면 번호를 화면에 냅니다). 같은 일을 `bash week16/e8-rollback.sh`가 `helm history`에서 차트가 1.19.11인 마지막 리비전을 골라 합니다. 장애 복구라면 번호를 `helm history`로 직접 확인해 적습니다.
2. `bash week16/recover.sh`: 기록해 둔 변경 전 차트와 값으로 `helm upgrade --reset-values`를 합니다. 현재 릴리스가 기록의 before도 after도 아니면 아무것도 바꾸지 않고 멈춥니다.
3. `bash common/kind/down.sh`로 클러스터를 지우고 `CILIUM_VERSION=1.19.11 bash common/kind/up.sh week16`으로 다시 만듭니다.

e4와 e7(에이전트 재시작)은 재시작 전 DaemonSet 리비전을 기록하고, 실패하면 `kubectl -n kube-system rollout undo ds/cilium --to-revision=<번호>` 명령을 알려 줍니다.

`cleanup.sh`는 버전을 바꾸지 않습니다. 소유 표시와 UID가 맞는 `w16-restart` 네임스페이스와 preflight 객체만 지웁니다. 상태 폴더의 기록과 증적 로그는 지우지 않습니다.

## 롤백 전후 CRD 비교 (e6, e8)

롤백이 CRD를 되돌리는지 보려면 업그레이드 전의 값이 있어야 합니다. e6이 업그레이드 전과 직후, e8이 롤백 직전과 직후의 CRD 스냅샷을 남기고 e8이 이름별로 대 봅니다. 출력의 판정 열은 스냅샷 줄을 비교한 결과입니다(되돌아옴, 되돌리지 않음, 변화 없음, 기타). 스키마 버전 레이블이 바뀌지 않은 CRD는 전과 후가 같아 이 비교로는 되돌림 여부를 알 수 없습니다. 본문의 예상은 소스를 읽은 해석(v1.19.11 오퍼레이터는 레이블이 더 높은 CRD를 갱신하지 않는다)이고 실행으로 확인한 값이 아닙니다.

## 측정 방법

`client`(같은 노드), `client-x`(다른 노드), `client-l7`(다른 노드, L7 정책)이 0.2초 간격으로 새 연결을 만들고 `uptime초 상태코드`를 남깁니다. 작업 시작부터 끝난 뒤 15초까지의 시도 수, 실패 수, 성공 사이 최장 간격을 냅니다. 이 숫자는 **요청 실패와 무응답 간격의 표본**이고 에이전트가 없었던 시간이나 서비스 중단 시간이 아닙니다. 시간 초과가 1초라 그보다 짧은 끊김은 분해하지 못하고 기존 연결의 단절은 보지 않습니다. 클라이언트 세 개가 모두 `kind-worker`에 있습니다.

## 공유 로그 비식별화

`record()`가 스크립트의 출력 전부를 증적 폴더(권한 700)에 저장합니다. 이 로그에는 노드와 Pod 이름, 주소, Helm 값이 남을 수 있고 sysdump는 그보다 많습니다. 공유하기 전에 아래를 지킵니다.

| 대상 | 규칙 |
| --- | --- |
| 증적 로그, 스크린샷 | `bash week16/mask.sh < 로그 > 공유용.txt`로 IPv4(문서용 대역 192.0.2.x), MAC, 홈 경로, VM 이름, Bearer와 token, secret, password 값, 40자 넘는 긴 문자열, PEM 블록을 바꿉니다. 정규식 치환이라 완전하지 않으므로 결과를 직접 읽고 `grep`으로 남은 값을 찾습니다. 공유에는 마스킹한 사본만 씁니다 |
| `helm get values` 출력 | 실습 값에는 인증 정보가 없지만 실제 클러스터의 값에는 있을 수 있습니다. 전체를 붙이지 않고 필요한 키만 보입니다. 증적 로그와 상태 폴더의 값 파일은 공유하지 않습니다 |
| sysdump zip | 이 실습의 스크립트는 sysdump를 만들지 않습니다. 직접 만들었다면 zip을 공유하지 않고 `bash week16/scan-sysdump.sh <zip>`으로 파일별 의심 패턴 줄 수만 본 뒤 helm 값 파일, Hubble 플로우 파일, ConfigMap, 로그를 직접 열어 확인합니다. 공유가 필요하면 범위를 줄여 다시 만들고(`--node-list`, `--logs-since-time`, `--logs-limit-bytes`), 쓸 파일만 마스킹한 사본으로 바꿉니다. zip과 압축 해제물은 저장소에 넣지 않습니다(`week16/.gitignore`) |
| `b-e3`가 내는 zip 파일 이름 | 이름에 노드와 Pod 이름이 들어 있어 `mask.sh`를 거쳐 냅니다 |
| 토큰, Secret | 이 실습은 토큰을 쓰지 않습니다. Secret의 내용을 읽는 명령은 만들지 않았습니다(`e1`은 Helm 릴리스 Secret의 이름만 나열합니다) |

`mask.sh`와 `scan-sysdump.sh`는 합성 입력으로 변환만 확인했고 클러스터 출력과 실제 sysdump로는 시험하지 않았습니다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 환경 | 블로그 초안의 k3s 단일 노드와 새 VM(`cilium-lab-up`)은 쓰지 않습니다. 새 kind 3노드 클러스터입니다 |
| 설치 값 | `clusterPoolIPv4PodCIDRList` 대신 `values.yaml`(ipam kubernetes)을 씁니다 |
| preflight | kube-proxy를 남긴 클러스터라 `k8sServiceHost/Port`를 넣지 않습니다(ConfigMap이 대체 모드일 때만 넣습니다) |
| E4 | 1초 루프를 `kubectl exec`로 도는 대신 Pod 명령으로 0.2초 루프를 돕니다. `/tmp` 파일은 없습니다 |
| E6 | `helm repo add` 대신 `--repo`를 씁니다. `upgradeCompatibility=1.19`는 문서의 권고(처음 설치한 버전)를 따른 값이고, v1.20.5 차트에서 이 값을 비교하는 가장 높은 기준이 1.18이라 효과가 없다는 것이 소스를 읽은 해석입니다. E2가 렌더 차이로 확인합니다(실행 전) |
| 책 모니터링 | `monitoring-example.yaml`, Prometheus 값, `cilium connectivity test`, `sysdump` 실행은 만들지 않았습니다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E8, B-E1~E3, C-E0~E4, 정리, 복구 | NOT RUN |
| `bash -n`(스크립트 22개), 매니페스트·kind·values YAML 파싱 | STATIC ONLY, 2026-12-20 |
| `crd_snapshot`의 jq 식, e8의 비교 awk, `mask.sh`, `scan-sysdump.sh` | 합성 입력으로 변환만 확인(STATIC ONLY). 실제 CRD 출력으로는 확인하지 못했습니다 |
| `guard.sh`의 노드, 생성 기록, 차트 버전, 이미지 버전 확인 | NOT RUN(클러스터가 없어 실제 출력으로 확인하지 못했습니다) |

예상값은 블로그, 책, 문서, 소스 서술에서 가져온 것이고 실행 결과가 아닙니다. 값이 다르면 실제 출력을 기록하고 원인을 단정하지 않습니다.
