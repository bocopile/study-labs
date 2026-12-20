# 14주차: WireGuard 투명 암호화 (책 14장)

kind 3노드(control-plane 1, worker 2, native routing, kube-proxy 대체)에 암호화를 끈 채 Cilium 1.20.5를 설치하고, 켜기 전후의 노드 사이 패킷을 캡처합니다. 본문은 블로그의 14장 글이고, 본문의 LAB ID와 아래 표의 ID가 같습니다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN입니다. 스크립트는 `bash -n` 문법 검사와 매니페스트 YAML 파싱만 했고(STATIC ONLY) 본문에 적힌 예상 값은 책, 문서, 소스에서 나온 것이지 실행 결과가 아닙니다.

## 선행 조건과 환경

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| 환경 | B(노드가 여럿인 kind). 외부 접속은 이미지(Docker Hub의 `nicolaka/netshoot`, `nginx`)를 받을 때만 씁니다. 분류는 `INDEX.md`의 정의입니다 |
| VM | `cilium-book`(Ubuntu 26.04 arm64, CPU 8, 메모리 24GiB, 디스크 100GiB). 3주차의 `cilium-lab`은 메모리 때문에 꺼 둡니다 |
| 클러스터 | kind 노드 3대(Kubernetes v1.33.4, `week14/kind.yaml`), 클러스터 이름 `kind`, context `kind-kind`. 같은 이름의 클러스터가 있으면 `up.sh`가 멈춥니다. 매니페스트가 노드 이름 `kind-worker`, `kind-worker2`를 고정하므로 `CLUSTER_NAME`을 바꾸면 가드가 거부합니다 |
| 도구 | VM 안에 Docker, kind v0.30.0, kubectl v1.33.4, Helm v3.19.0, Cilium CLI v0.20.3, `jq`, `perl`(`mask.sh`용. VM 설치 목록(`vm/cilium-book.yaml`)에 있는지는 이번에 확인하지 않았습니다)(`common/kind/env.sh`) |
| 커널 | kind 노드는 VM 커널을 함께 씁니다. WireGuard 지원은 E1이 `modinfo`와 `/boot/config-*`로 읽고, 둘 다 없으면 멈추라고 안내합니다 |
| 소유자 | `cilium-w14`(`week14/lib.sh`의 `LAB_OWNER`). 객체의 주석 `study-labs.dev/owner`로 표시합니다. 표시 없는 같은 이름의 객체는 덮어쓰거나 지우지 않고 멈춥니다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`(`LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있습니다). 저장소와 마운트 안은 거부합니다 |

## 가드

모든 스크립트가 `week14/lib.sh`를 통해 `week14/guard.sh`를 불러옵니다.

- `common/kind/lib.sh`의 `require_context`가 VM 이름(`lima-cilium-book`)과 context(`kind-kind`)를 확인합니다.
- `require_env_b`가 `CLUSTER_NAME=kind`, 노드 3대와 `kind-worker`, `kind-worker2`의 존재, Cilium 차트 1.20.5, `kube-proxy-replacement=true`, `routing-mode=native`를 확인하고 어긋나면 실행을 거부합니다. E1~E4가 시작할 때 부릅니다.
- E3는 암호화가 켜져 있어야 하고(`require_wg_on`), E4는 꺼져 있어야 하며(`require_wg_off`) 같은 이름의 Pod(`web`, `client`, `client-host`)가 없어야 합니다. 있으면 멈추고 `cleanup.sh`를 안내합니다.
- 이 가드는 읽기만 합니다. `cleanup.sh`는 `require_context`만 부릅니다(설정이 어긋난 클러스터도 지울 수 있게 하려는 것입니다).

## 실행 순서 (cilium-book VM 안, `study-labs/Cilium`)

```bash
common/kind/up.sh week14
```

| LAB ID | 스크립트 | 환경 | 쓰기 | 선행 | 본문 절 | 결과 이미지 |
| --- | --- | --- | --- | --- | --- | --- |
| 준비 | `common/kind/up.sh week14` | B | kind 클러스터 `kind`와 Cilium 1.20.5 설치(암호화 끔) | 도커 | 실습 클러스터에서 켜기 전과 후를 비교하기 | 없음 |
| LAB-14-E1 | `week14/e1-before.sh` | B | 읽기 전용 | 준비 | 같은 절 | 1/4 |
| LAB-14-E2 | `week14/e2-enable.sh` | B | Helm 값(`encryption`)과 에이전트, operator 재시작 | E1의 중지 조건에 걸리지 않음 | 같은 절 | 없음 |
| LAB-14-E3 | `week14/e3-inspect.sh` | B | 읽기 전용 | E2 | 같은 절 | 2/4 |
| LAB-14-E5 | `week14/cleanup.sh` | B | 삭제: Pod 3개와 캡처 컨테이너(소유 표시가 있는 것만). Helm 값은 스크립트가 바꾼 값만 복구 | E4 전(E2를 했을 때), 마지막 | 같은 절의 같은 필터로 세 번 캡처하기 앞부분 | 없음 |
| LAB-14-E4 | `week14/e4-capture.sh` | B | Pod 3개, 캡처 컨테이너, Helm 값(`encryption`), pcap 파일 | 암호화가 꺼진 상태(E2를 했다면 E5 먼저) | 같은 절 3개 하위 절과 hostNetwork 반례 | 3/4, 4/4 |
| kind 정리 | `common/kind/down.sh` | B | kind 클러스터 `kind` 삭제(그 안의 모든 것) | 마지막 | 정리 | 없음 |

- 본문 순서는 E1, E2, E3, E5(E2를 했을 때만), E4입니다. E5는 번호가 뒤지만 `cleanup.sh` 하나이고 E4 앞에서도 부릅니다. 이전 번호 체계(원고 `EXPERIMENTS-TODO.md`의 LAB-14-01~03)는 이 표가 대신합니다.
- E4는 암호화를 스스로 켭니다(1단계 끈 상태, 2단계 켠 뒤, 3단계 hostNetwork). E2를 먼저 했다면 E5로 되돌린 뒤 시작합니다.
- 본문의 명령으로 직접 만든 객체(소유 표시가 없는 것)와 손 명령으로 바꾼 Helm 값은 `cleanup.sh`가 건드리지 않습니다. 그때는 본문의 끄는 명령이나 `common/kind/down.sh`를 씁니다.
- 중간에 멈춘 뒤 다시 실행해도 같은 객체를 `owned_apply`로 갱신합니다. 소유 표시 없는 같은 이름의 객체가 있으면 멈춥니다.

## 공유 로그 비식별화

`record()`가 스크립트의 출력 전부를 증적 폴더(권한 700)에 저장합니다. 이 로그와 pcap에는 노드와 Pod 주소, Docker 브리지 이름, MAC, WireGuard 공개키, 시험 토큰이 남을 수 있으므로 아래를 지킵니다.

| 대상 | 규칙 |
| --- | --- |
| pcap(`w14-pcap-*/{before,after,hostnet}.pcap`) | 공유하지 않고 저장소에 넣지 않습니다. 증적 폴더는 저장소 밖에 있고(`evidence_dir`가 확인), `week14/.gitignore`가 `*.pcap`을 제외합니다. 필요 없으면 직접 지웁니다 |
| 토큰 줄, hex 덤프 | `e4-capture.sh`가 로그에 내지 않고 pcap 폴더의 `<단계>-bearer.txt`, `<단계>-hex.txt`에 씁니다. 공유 금지입니다 |
| 공개키 | `e2`, `e3`, `e4`가 앞 6자만 냅니다. 상태 줄의 `Pubkey`는 `sed`로 가리므로 줄 형식이 다르면 가려지지 않습니다. 개인키는 에이전트의 키 파일(`cilium_wg0.key`)에만 있고 이 스크립트가 읽지 않습니다 |
| peer 값 | endpoint와 allowed-ips는 개수만, `last-handshake-time`과 `transfer-tx`, `transfer-rx`만 냅니다. `cilium-dbg debuginfo` 전체는 출력하지 않습니다. 이 출력에 개인키 필드가 있는지는 확인하지 못했고 손 명령으로 전체를 볼 때도 공유하지 않습니다 |
| 주소와 이름 | 로그를 공유해야 하면 `week14/mask.sh < 로그 > 공유용.txt`로 IPv4를 문서용 대역(192.0.2.x 등)으로, MAC, 브리지 이름, 44자 키, `Bearer` 값, 홈 경로, VM 이름을 바꿉니다. 정규식 치환이라 완전하지 않으므로 결과를 직접 훑어봅니다 |
| 토큰 | 시험 문자열 `MYSECRETTOKEN`만 씁니다. 실제 토큰을 넣지 않습니다 |

`mask.sh`는 합성 입력으로 변환만 확인했고(클러스터 출력으로는 시험하지 않음) 클러스터를 쓰지 않습니다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 환경 | 블로그와 같습니다(kind 3노드, native routing, kube-proxy 대체). 책 kind 설정도 같습니다 |
| `Peers` 예상 | 문서는 노드 수에서 1을 뺀 값(예시 `Peers: 2`)이고 책 출력은 노드 세 대에서 3입니다. 원인은 가르지 못했고, 실행 값은 사용자가 기록합니다 |
| 터널 모드 | 책처럼 native만 만듭니다. 터널 모드의 이중 캡슐화는 확인하지 않습니다 |
| 설치 | 책은 켠 채 설치한 뒤 끕니다. 여기는 끈 채 설치합니다 |
| IPAM | 책 values에는 `ipam.mode`가 없어 cluster-pool(10.0.0.0/8)이 되고 `ipv4NativeRoutingCIDR` 10.244.0.0/16과 어긋납니다. `kubernetes`로 고정했습니다 |
| 버전 | 책 스크립트는 1.18.4, 여기는 1.20.5 |
| 브리지 이름 | 책의 `docker network list` JSON의 `network_interface`는 Docker에 없는 필드로 보입니다(책 출력의 `docker1`, 10.89 대역). `br-<네트워크 ID 12자>`로 만듭니다 |
| 재시작 | 책 본문의 `helm rollout restart`는 없는 명령입니다. `kubectl rollout restart`를 씁니다 |
| testbed | 책의 Deployment, anti-affinity, NodePort Service, nginx-unprivileged 대신 `nodeName` Pod와 nginx(80)를 씁니다 |
| 캡처 | 블로그는 kind 브리지의 pcap 한 벌(세 단계 같은 필터)입니다. 책은 노드 셸에서 `tcpdump`를 돌립니다 |
| 출력 | 책의 `jq .encryption` 전체 출력 대신 위 마스킹 요약을 냅니다(공유 로그용). 전체가 필요하면 손 명령으로 보되 공유하지 않습니다 |
| 이미지 | `nicolaka/netshoot:v0.14`와 `nginx:1.29.1`을 digest로 고정했습니다. digest는 이번에 레지스트리에서 다시 확인하지 않았고 linux/arm64 지원도 확인하지 않았습니다 |

## 만들지 않은 것

- 터널 모드(`routingMode: tunnel`) 캡처, 노드 암호화(`encryption.nodeEncryption`), strict mode 실습은 스크립트가 없고 본문도 책과 문서의 설명만 씁니다.
- `to-crypto`, `from-crypto` 이벤트와 Hubble의 `--encrypted` 필터 관찰은 15주차 범위이고 이 폴더에 없습니다.

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E5(`cleanup.sh`) | NOT RUN |
| `bash -n`(`lib.sh`, `guard.sh`, `helpers.sh`, `e1~e4`, `cleanup.sh`, `mask.sh`), 매니페스트·kind·values YAML 파싱 | STATIC ONLY, 2026-12-19 |
| `helpers.sh`의 jq 요약과 `mask_pubkey`, `mask.sh` | 합성 입력으로 변환만 확인(STATIC ONLY). 실제 `debuginfo` 출력의 필드 이름과 상태 줄 형식으로는 확인하지 못했습니다 |
| `week14/guard.sh`의 노드, 차트 버전, KPR, 라우팅 모드 확인 | NOT RUN(클러스터가 없어 실제 출력으로 확인하지 못했습니다) |

예상값은 블로그, 책, 문서, 소스 서술에서 가져온 것이고 실행 결과가 아닙니다. 값이 다르면 실제 출력을 기록하고 원인을 단정하지 않습니다.
