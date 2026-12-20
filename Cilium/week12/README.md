# 12주차 Network Policy (책 12장)

앞 글(IP에서 identity까지)과 2편(선택자, entity, CIDR, deny)의 실습입니다. 본문의 LAB ID와 아래 표의 ID가 같습니다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN입니다. 스크립트는 `bash -n` 문법 검사만 했고(STATIC ONLY), 출력의 EXPECTED는 문서와 소스에서 나온 예상이지 실행 결과가 아닙니다.

## 선행 조건과 환경

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| 환경 A | `cilium-lab` VM. k3s v1.36.7+k3s1 노드 1대(`common/lib.sh`의 `LAB_K3S_VERSION`), arm64. 본편과 2편은 모두 여기서 합니다 |
| 환경 B | `cilium-book` VM 안의 kind 3노드(Kubernetes v1.33.4, `common/kind/env.sh`). `week12/extra`의 책 확장 예제(E8~E15)만 씁니다. 본문 흐름 밖입니다 |
| 소유자 | 두 환경 모두 `cilium-w12`(`LAB_OWNER`). 소유 표시가 없는 같은 이름의 객체는 건드리지 않습니다 |
| 이미지 | 테스트 Pod `nicolaka/netshoot:v0.14@sha256:7f08...d09a2`(`guard.sh`의 `W12_NETSHOOT_IMAGE`), 서버 Pod `busybox:1.36`(태그만 고정). netshoot digest는 5주차 kind 매니페스트에서 가져왔고 이번에 레지스트리에서 다시 확인하지 않았습니다. arm64에서 받아지는지는 실행 전에는 미확인입니다 |
| 정책 집행 모드 | 표와 본문은 `default` 모드 기준입니다. `guard.sh`의 `require_agent`가 `cilium-config`의 `enable-policy`가 `default`(또는 키 없음)인지 봅니다. 키 이름은 v1.20.5 문서의 플래그 이름에서 읽었고 실행으로 확인하지 않았습니다 |

`cilium-lab`을 만드는 방법은 [common/README.md](../common/README.md), 3주차 안내에 있습니다.

```bash
# Mac
limactl start cilium-lab
limactl shell cilium-lab
```

```bash
# cilium-lab VM 안
cd /mnt/study-labs/Cilium
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
cilium status --wait
```

## 1. 앞 글: 환경 A (`week12/`)

| LAB ID | 스크립트 | 쓰기 | 선행 | 본문 절(앞 글) | 결과 이미지 |
| --- | --- | --- | --- | --- | --- |
| LAB-12-E1 | `bash week12/e1-setup.sh` | 네임스페이스 `w12-lab`, Pod 2개 | 기본 VM, 이미지 다운로드, 빈 `w12-lab` | 8080만 열면 9113은 어떻게 보이나요? | 1/5 (E2와 함께) |
| LAB-12-E2 | `bash week12/e2-port-policy.sh` | CiliumNetworkPolicy `webserver-8080-only`, 요청 | E1, 다른 정책 없음 | 같은 절 | 1/5 |
| LAB-12-E3 | `bash week12/e3-identity.sh` | 없음(읽기) | E1 | Pod IP와 identity 번호가 이어지는지 읽기 | 2/5 |
| LAB-12-E7 | `bash week12/e7-identity-count.sh`, 정리는 `--cleanup` | 네임스페이스 `w12-id-lab`, Pod 4개 | crd 모드, 초기 identity 0개. E1과 독립 | 라벨 값만 다른 Pod를 늘리면 identity가 늘어나나요? | 3/5 |
| LAB-12-E4 | `bash week12/e4-policymap.sh [endpoint 번호]` | 없음(읽기) | E1, E2 정책 | 정책 맵을 직접 읽으려면 | 4/5 |
| LAB-12-E5 | `bash week12/e5-drop.sh` | 9113 요청 1건 | E1, E2 정책 | drop 이벤트 읽기 | 5/5 |
| LAB-12-E6 | `bash week12/cleanup.sh` (`--policy-only`) | `w12-lab` 삭제 | E1 또는 부분 생성 | 실습 정리 | 없음 |

본문 순서는 E1, E2, E3, E7, E4, E5, E6입니다(E7은 identity 절에 있습니다). 2편을 이어서 하려면 E6의 전체 정리를 2편 뒤로 미루고, E2 정책만 `--policy-only`로 지웁니다.

## 2. 2편: 환경 A (`week12/part2/`)

| LAB ID | 스크립트 | 쓰기 | 선행 | 본문 절(2편) | 결과 이미지 |
| --- | --- | --- | --- | --- | --- |
| LAB-12B-E1 | `bash week12/part2/hyphen.sh` | 정책 `w12-hyphen`, test Pod의 라벨 하나 | LAB-12-E1, 다른 정책 없음(E2 정책은 `cleanup.sh --policy-only`로 먼저 지움) | 하이픈 하나가 AND를 OR로 바꾸는 이유는 무엇일까요? | 1/2 |
| LAB-12B-E2 | `bash week12/part2/invalid.sh` | 정책 `w12-invalid`(선택자에 맞는 Pod 없음) | LAB-12-E1 | YAML은 적용됐는데 정책이 먹지 않으면 어디를 보나요? | 2/2 |
| LAB-12B-E3 | `bash week12/part2/cleanup.sh` | 두 정책 삭제, test 라벨 복구 | E1과 위 둘 중 하나 이상 | 같은 절 끝, 실습 정리 앞 | 없음 |

실행 순서는 `bash week12/cleanup.sh --policy-only` → `part2/hyphen.sh` → `part2/invalid.sh` → `part2/cleanup.sh` → `week12/cleanup.sh`입니다. 도중에 멈췄을 때도 `part2/cleanup.sh`를 먼저 실행합니다. 라벨 복구는 원래 값과 Pod UID를 기록해 두었다가 같은 Pod일 때만 되돌립니다.

### 표 칸과 스크립트의 대응

2편의 "누가 어느 포트에 닿나" 표 8행 가운데 `hyphen.sh`가 채우는 것은 앞 4행(하이픈 없음, 하이픈 있음 두 열)뿐입니다. 스크립트는 단계마다 `[표 칸: ...]`을 붙여 어느 칸인지 냅니다.

| 단계(스크립트 출력) | 정책 모양 | test의 라벨 | 8080 | 9113 | 표 칸 |
| --- | --- | --- | --- | --- | --- |
| AND, 라벨 없음 | 하이픈 없음 | 없음 | 실패 | 실패 | 라벨 없는 Pod x 하이픈 없음 |
| OR, 라벨 없음 | 하이픈 있음 | 없음 | 응답 | 실패 | 라벨 없는 Pod x 하이픈 있음 |
| OR, test 라벨 | 하이픈 있음 | 있음 | 응답 | 응답 | test Pod x 하이픈 있음 |
| AND, test 라벨 | 하이픈 없음 | 있음 | 응답 | 실패 | test Pod x 하이픈 없음 |

위 값은 스크립트가 기대하는 값(`probe`의 인자)이며 실행 결과가 아닙니다.

**한계: "라벨 없는 Pod"는 별도 Pod가 아닙니다.** `hyphen.sh`는 같은 `test` Pod에서 `app.kubernetes.io/name=test` 라벨을 뗀 상태와 붙인 상태를 비교합니다(`lab_change_metadata`). Pod IP는 그대로이고 라벨이 바뀌면서 identity가 바뀌므로, 라벨 반영을 기다리는 `sleep 15`가 충분한지는 실행으로만 알 수 있습니다. 표의 나머지 4행(다른 네임스페이스의 test 라벨 Pod, `metrics`의 `metrics-collector`의 두 포트, 클러스터 밖)은 이 스크립트에 대응이 없고 규칙 구조와 소스에서 읽은 판정입니다. `metrics-collector`는 아래 환경 B의 E9가 별도 Pod로 확인합니다. 다른 네임스페이스의 test 라벨 Pod와 클러스터 밖은 어느 스크립트에도 없습니다.

## 3. 판정 기준이 명령 블록과 다른 곳

- 본문의 `probe` 명령 블록은 curl이 실패하면 모두 "실패"로 적습니다. 스크립트(`lib-week.sh`의 `probe_port`)는 curl 종료 코드 28(시간 초과)이면서 같은 시도의 Hubble `POLICY_DENIED` 이벤트(Pod IP, 출발·목적 TCP 포트, 시작 시각 일치)가 있을 때만 "정책 drop 확인"으로 보고, 그 밖의 실패와 이벤트 불일치는 "미판정"입니다. 같은 환경에서도 두 경로의 판정 강도가 다릅니다.
- E2 스크립트는 `w12-lab`의 CiliumNetworkPolicy 또는 NetworkPolicy, 클러스터 범위 CCNP가 있으면 멈춥니다.
- E1이 Ready 대기에 성공하면 완료 표식(`study-labs.dev/w12-ready`)을 남기고, 이후 스크립트는 표식과 Pod 소유권·Ready 상태를 확인한 뒤 `WEB_IP`를 다시 읽습니다.
- E5는 `mktemp`로 임시 파일을 만들고 종료할 때 지웁니다. monitor 출력은 화면에 나옵니다.
- E7은 `run-id`가 identity에 포함되는지와 두 시점의 identity 수·번호를 출력으로 확인합니다. 기존 identity가 0이 아니면 이전 실습의 잔여로 보고 중단합니다.

## 4. 증적과 공유 전 마스킹

`record`(common/evidence.sh)는 스크립트의 stdout과 stderr를 있는 그대로 VM의 `$HOME/cilium-lab-evidence/`에 저장합니다. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있습니다. 로그에는 다음이 들어갑니다.

| 스크립트 | 로그에 남는 것 |
| --- | --- |
| E2, E3, E4 | Pod IP(endpoint list, IP cache), CiliumIdentity 전체 YAML(라벨) |
| E2, E5, 2편 | Hubble 이벤트 JSON 한 건(노드 이름, 출발·도착 IP, Pod 이름, 라벨) |
| E5 | monitor 출력(Pod IP, 포트) |

비밀 값(토큰, Secret)을 출력하는 스크립트는 없지만, 로그를 글, 이슈, 외부 AI 도구에 붙이기 전에 아래 절차를 따릅니다.

1. 원본 로그는 공유 대상이 아닙니다. 공유용 사본을 만듭니다.
   ```bash
   # cilium-lab VM 안
   bash week12/redact.sh < "$HOME/cilium-lab-evidence/<로그 파일>" > "$HOME/shared.txt"
   ```
2. 결과를 직접 읽고 남은 주소와 비밀 단어를 찾습니다.
   ```bash
   grep -nE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' "$HOME/shared.txt"
   grep -niE 'token|secret|passw|authorization|api.?key|bearer|BEGIN' "$HOME/shared.txt"
   ```
3. `redact.sh`는 IPv4(처음 나온 순서대로 192.0.2.1부터), MAC, `lima-*` 호스트 이름, `/home/<사용자>`, 비밀 이름 뒤의 값, 40자 넘는 문자열, PEM 블록을 바꿉니다. IPv6, Pod 이름, 라벨은 바꾸지 않습니다. 합성 입력으로 macOS의 sed와 awk에서만 확인했고 VM의 GNU sed에서는 실행하지 않았습니다.
4. 마스킹했다고 안전하다고 보지 않습니다. 사본을 훑어 본 뒤 올립니다. 스크립트의 첫머리 `# 주의` 줄이 로그에도 남습니다.

## 5. 정리 순서

1. 앞 글만 했다면 `bash week12/cleanup.sh`로 `w12-lab`을 지웁니다. 소유 표시(`cilium-w12`)와 라벨(`study-lab=cilium-w12`)이 모두 맞고 조회한 UID가 같은 네임스페이스만 지웁니다. 명령 블록으로 만든 네임스페이스는 소유 표시가 없어 스크립트가 지우지 않으므로 `kubectl delete namespace w12-lab`을 직접 씁니다.
2. E7을 했다면 `bash week12/e7-identity-count.sh --cleanup`. 실패했을 때도 같은 명령을 씁니다. identity는 Operator의 가비지 컬렉션이 정리하므로 바로 0이 아닐 수 있습니다.
3. 2편까지 했다면 `bash week12/part2/cleanup.sh`를 먼저, 그다음 `bash week12/cleanup.sh`.
4. 환경 B는 `bash week12/extra/cleanup.sh`(소유 표시가 있는 객체만) 또는 `bash common/kind/down.sh`(생성 기록의 노드 ID가 맞을 때만 클러스터 삭제).
5. VM은 남깁니다. `cilium-book`을 더 쓰지 않으면 Mac에서 `limactl stop cilium-book`.

## 6. 환경 B: 책 확장 예제

[extra/README.md](extra/README.md)에 있습니다. 본문이 호출하지 않는 보존 예제이고, 2편 끝에 어느 절의 확장인지 표가 있습니다. 환경 A의 결과와 환경 B의 결과를 같은 표에 섞지 않습니다(Kubernetes 버전, 노드 수, 클라이언트 Pod 구성이 다릅니다).

## 7. 블로그 결과 이미지 자리

`BLOG.md`의 `결과 IMG k/N` 주석 자리에 사용자가 실행 화면을 넣습니다. 값은 모두 예상이며 미검증입니다.

| 편 | 자리 | 스크립트 | 파일 |
| --- | --- | --- | --- |
| 앞 글 | 1/5 | E1(`e1-setup.sh`), E2(`e2-port-policy.sh`) | `assets/results/w12-r01.png` |
| 앞 글 | 2/5 | E3(`e3-identity.sh`) | `w12-r02.png` |
| 앞 글 | 3/5 | E7(`e7-identity-count.sh`) | `w12-r03.png` |
| 앞 글 | 4/5 | E4(`e4-policymap.sh`) | `w12-r04.png` |
| 앞 글 | 5/5 | E5(`e5-drop.sh`) | `w12-r05.png` |
| 2편 | 1/2 | LAB-12B-E1(`part2/hyphen.sh`) | `w12-r06.png` |
| 2편 | 2/2 | LAB-12B-E2(`part2/invalid.sh`) | `w12-r07.png` |
