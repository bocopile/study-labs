# 4주차: IP Address Management (책 4장)

파드 IP는 누가 나눠 주는지, 풀이 모자라면 어디를 보는지를 직접 확인한다. 본문은 블로그의 4주차 글(Cilium Up & Running 4장)이다. 이 문서의 모든 실습은 상태가 NOT RUN이다. 스크립트는 관측한 값(OBSERVED)과 명령 출력만 내고 해석은 읽는 사람이 한다.

## 선행 조건

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| Kubernetes | k3s v1.36.7+k3s1, 노드 1대(Kubernetes v1.36.7). `common/lib.sh`의 `LAB_K3S_VERSION`과 `vm/cilium-lab.yaml`이 같은 값을 쓴다 |
| VM | E1은 기본 `cilium-lab`. E2는 `cilium-lab-ipam29`, E3와 E4는 `cilium-lab-mpool`(일회용, `installCilium=false`로 생성). E6, E8, E9는 `cilium-lab-fault`(기본 설치 값 그대로 새로 만든 일회용 VM, 2026-12-20 추가). E7, E10, E11은 읽기 전용이라 격리 VM 어디서든 쓴다. E10, E11, cleanup은 노드 수를 보지 않지만 E11이 읽는 에이전트 줄은 `ds/cilium`이 고른 파드 하나의 값이라 노드가 한 대일 때만 해석이 분명하다 |
| 호스트 | Apple Silicon Mac, Lima 2.x. VM마다 메모리 8GiB를 쓰므로 한 번에 하나만 켠다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있다. 로그에는 호스트 이름, 홈 경로, IP, MAC이 남으므로 공유 전에 `bash week12/redact.sh < "$HOME/cilium-lab-evidence/<로그 파일>" > "$HOME/shared.txt"`로 마스킹한다(사용법과 한계는 [week12/README.md](../week12/README.md), 이 주차 로그로는 실행해 본 적 없음) |
| 이미지 | nginx는 `nginx:1.27.5`로 고정했다(매니페스트와 E6, E8, E9의 `NGINX_IMAGE` 변수). 태그가 이 VM에서 내려받아지는지는 확인하지 못했다. 이미지를 받는 시간이 `ContainerCreating`에 섞이지 않게 실험 전에 `sudo k3s crictl pull nginx:1.27.5`로 미리 받아 두는 것을 권한다(이 명령도 실행해 확인하지 못했다) |

[3주차](../week03/README.md)에서 기본 VM을 만든 상태에서 시작한다. 블로그 본문에서 인용한 Kubernetes 소스(v1.34.0, v1.37.2)와 실습 VM의 Kubernetes(v1.36.7)는 버전이 다르다. 확인한 범위는 블로그와 자료 대장에 적었다.

## 1. VM 준비 (Mac, `study-labs` 루트)

E1은 3주차의 `cilium-lab`을 그대로 쓴다. 꺼져 있으면 `limactl start cilium-lab` 뒤 `limactl shell cilium-lab`로 들어간다.

E2~E4는 Cilium 설치 값(노드 PodCIDR 크기, IPAM 모드)을 바꾸므로 **기본 `cilium-lab`에서 실행하지 않는다.** 설치 값은 설치 뒤에 바꿀 수 없어서(풀 마스크 변경 불가, 모드 변경은 새 클러스터 권장) 별도 VM을 만든다. E2는 아래 VM이 필요하다.

```bash
limactl list                                  # 같은 이름이 있으면 스크립트가 멈춘다. 스크립트는 VM을 지우지 않는다
bash Cilium/vm/create-vm.sh ipam29            # 켜져 있는 다른 cilium-lab* VM은 멈추고(메모리) installCilium=false 로 만든다
limactl shell cilium-lab-ipam29
```

E3와 E4는 `bash Cilium/vm/create-vm.sh mpool`로 `cilium-lab-mpool`을 만든다. E6, E8, E9(오퍼레이터와 에이전트를 멈추는 실험 포함)는 설치 값을 바꾸지 않으므로 `bash Cilium/vm/create-vm.sh fault`로 만든다(`installCilium=false`를 주지 않아 Cilium까지 설치된다). 스크립트는 `limactl start --name=<이름> --tty=false [--param installCilium=false] Cilium/vm/cilium-lab.yaml`을 감싼 것이다(Mac에서 실행, VM 안에서는 쓰지 않는다). `cilium-lab-fault`는 사용자가 2026-12-20에 처음 만들었다. 그 VM에서 `e6-pod-release.sh`가 `daemonsets.apps "cilium" not found`로 멈췄고(Cilium이 설치되지 않았거나 설치가 끝나지 않은 VM), 그래서 가드에 Cilium 설치 여부 검사를 추가했다(아래 가드 절). E2 VM은 E3 전에 `limactl delete -f cilium-lab-ipam29`로 지운다(VM 안의 상태와 증적이 함께 없어진다). clone 위치가 `~/IdeaProjects/study-labs`가 아니면 [기본 환경 안내](../common/README.md)의 마운트 옵션을 함께 준다.

가드는 스크립트 안에 있다.

- `week04/guard.sh`의 `require_isolated_context`가 호스트 이름(`lima-cilium-lab-ipam29`, `lima-cilium-lab-mpool`), kubeconfig, context, 단일 노드와 k3s 버전을 확인한다. 이름이 다르면 실행을 거부한다.
- 기본 `cilium-lab`(`lima-cilium-lab`)에서는 설치 스크립트(`e2-install-small-pool.sh`, `e3-install-multipool.sh`)와 E3, E4, E8, E9가 항상 거부된다.
- `require_cluster_pool_vm`(E6, E8, E9)은 `lima-cilium-lab-fault`와 `lima-cilium-lab-ipam29`만 받고, E6은 기본 VM을 `LAB04_BASE_VM_CONTROL=yes`와 함께 대조군으로만 받는다. `require_isolated_server`(E7)는 노드 수를 보지 않고 호스트 이름과 kubeconfig만 본다(읽기 전용 스크립트용).
- E8은 `cilium-operator` 복제본을, E9는 `cilium` DaemonSet의 `nodeSelector`를 바꾼다. 바꾸기 직전에 원래 값과 객체 UID를 `~/.local/state/cilium-lab/<kube-system UID>/cilium-w04/` 아래 파일(`w04-e8-operator.json`, `w04-e9-agent.json`)에 저장하고, 끝날 때(EXIT 트랩)와 `--restore`, `cleanup.sh`가 UID가 같을 때만 되돌린다. 복구 뒤에는 값을 다시 읽어 확인하고(E8은 복제본 수, E9는 nodeSelector와 에이전트 파드 Ready) 실패하면 종료 코드가 1이고 기록은 남는다. 기록이 남아 있으면 E8, E9는 새로 시작하지 않고 `bash week04/e8-operator-down.sh --restore`(E9도 같은 형식)를 먼저 하라고 멈춘다. Ctrl-C나 세션 끊김으로 증적 파이프가 먼저 끊겨도 복구가 중단되지 않도록 복구 출력은 `w04-recover.log`에 쓰고 끝에 화면으로 복사를 시도한다. 그래도 안 되면 블로그 본문 LAB 06, 07의 복구 명령으로 직접 되돌린다. 이 구조는 합성 입력과 가짜 kubectl로만 확인했고 실제 클러스터에서는 실행해 본 적이 없다.
- `e2-pool-exhaustion.sh`만 대조군으로 기본 VM에서 돌릴 수 있고, `LAB04_BASE_VM_CONTROL=yes`를 명시해야 한다. 이때도 설치 값은 바꾸지 않고 여유가 `REPLICAS`보다 큰 경우에만 진행한다.
- Cilium 사전 검사(`require_cilium_ready`, E1, E2 고갈, E3 확인, E4, E6~E11이 거친다): kube-system에 DaemonSet `cilium`이 있는지, `cilium-agent` 파드가 모두 Ready인지, `cilium-config`의 `ipam`이 그 스크립트가 필요로 하는 모드인지를 먼저 본다(E6, E7, E8, E9는 `cluster-pool`, E2 고갈과 E11은 `cluster-pool` 또는 `kubernetes`, E3 확인과 E4는 `multi-pool`, E1과 E10은 모드를 따지지 않는다). 하나라도 맞지 않으면 kubectl 에러 대신 무엇이 없는지, VM을 어떻게 만들거나 설치해야 하는지(`limactl start --name=cilium-lab-fault --tty=false Cilium/vm/cilium-lab.yaml`을 `installCilium=false` 없이 쓰거나, 이미 만든 VM에서는 `bash common/install-cilium.sh`), 확인 명령(`kubectl -n kube-system get ds,deploy,pods`, `limactl list`)을 한국어로 알리고 종료 코드 1로 끝난다. `e2-install-small-pool.sh`, `e3-install-multipool.sh`는 Cilium을 설치하는 스크립트라 이 검사를 하지 않고, `cleanup.sh`와 E8, E9의 `--restore`는 Cilium이 멈춘 상태에서도 복구해야 하므로 건너뛴다. `agent_ipam`과 `ipam_line`의 실패 메시지도 DaemonSet 없음, 파드 NotReady, 명령 실행 실패, IPAM 줄 없음, 줄 형식 불일치로 나눠 낸다.
- 객체는 `cilium-w04` 소유자 표시로 만들고 지운다(`common/ownership.sh`). 표시 없는 같은 이름의 객체는 건드리지 않는다.

## 2. 실행 순서 (VM 안)

지시서(4장 IPAM 보강 작업 지시서)의 LAB 01~10과 이 저장소의 스크립트 ID는 이렇게 이어진다. 예전 E1~E4 이름은 그대로 두고 새 스크립트에 E6부터 번호를 붙였다.

| 지시서 LAB | 우선순위 | 내용 | 스크립트 ID | 스크립트 | 상태 |
| --- | --- | --- | --- | --- | --- |
| 01 | P0 | IPAM 모드 확인 | LAB-04-E1 | `e1-podcidr.sh` | NOT RUN |
| 02 | P0 | Node/CiliumNode CIDR 비교 | LAB-04-E1 | `e1-podcidr.sh` | NOT RUN |
| 03 | P0 | Pod 생성/삭제와 IP 반환 | LAB-04-E6 | `e6-pod-release.sh` | NOT RUN, 신규 |
| 04 | P1 | Worker 추가와 CIDR 할당 | LAB-04-E7 | `e7-worker-cidr.sh`(읽기 전용 골격, 노드 추가는 하지 않음) | NOT RUN, 신규 |
| 05 | P0 | IP 고갈 재현과 이벤트 분석 | LAB-04-E2 | `e2-install-small-pool.sh`, `e2-pool-exhaustion.sh` | NOT RUN |
| 06 | P1 | Operator 중단 영향 | LAB-04-E8 | `e8-operator-down.sh` | NOT RUN, 신규 |
| 07 | P1 | Agent 중단 영향 | LAB-04-E9 | `e9-agent-down.sh` | NOT RUN, 신규 |
| 08 | P1 | Multi-Pool 구성과 Pool별 할당 | LAB-04-E3, E4 | `e3-*.sh`, `e4-annotation-override.sh` | NOT RUN |
| 09 | 선택 | CIDR 충돌과 라우팅 장애 분석 | LAB-04-E10 | `e10-cidr-conflict.sh`(점검만, 충돌 만들기는 절차) | NOT RUN, 신규 |
| 10 | P1 | IPAM 모니터링과 장애 탐지 | LAB-04-E11 | `e11-monitoring.sh` | NOT RUN, 신규 |

각 LAB의 목적, 사전 조건, 명령, 실제 출력(전부 NOT RUN), 해석, 복구와 정리는 블로그 본문의 "직접 확인해 봅니다" 절에 있다.

```bash
cd /mnt/study-labs/Cilium
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
```

| ID | 스크립트 | VM | 쓰기 | 선행 |
| --- | --- | --- | --- | --- |
| LAB-04-E1 | `bash week04/e1-podcidr.sh` | `cilium-lab` | 읽기 전용 | Cilium 설치 |
| LAB-04-W | `bash week04/cidr-worksheet.sh 10.0.84.8/29 --used 4` | 어디서나 | 없음(계산만) | 없음 |
| LAB-04-E2 | `bash week04/e2-install-small-pool.sh` | `cilium-lab-ipam29` | Cilium 설치 | `installCilium=false` VM |
| LAB-04-E2 | `bash week04/e2-pool-exhaustion.sh` | `cilium-lab-ipam29` | 워크로드 | 위 설치 |
| LAB-04-E3 | `bash week04/e3-install-multipool.sh` | `cilium-lab-mpool` | Cilium 설치 | `installCilium=false` VM |
| LAB-04-E3 | `bash week04/e3-multipool-needed.sh` | `cilium-lab-mpool` | 풀, 네임스페이스, 워크로드 | 위 설치 |
| LAB-04-E4 | `bash week04/e4-annotation-override.sh` | `cilium-lab-mpool` | 풀, 파드 | E3 설치(E3 실행은 불필요) |
| LAB-04-E6 | `bash week04/e6-pod-release.sh` | `cilium-lab-fault`(또는 ipam29) | 파드 하나 | cluster-pool VM, 남는 칸 2개 이상 |
| LAB-04-E7 | `bash week04/e7-worker-cidr.sh before` 와 `after` | 격리 서버 노드 VM | 증적 폴더의 스냅샷 파일 하나(클러스터 쓰기 없음) | Worker는 사용자가 직접 추가 |
| LAB-04-E8 | `bash week04/e8-operator-down.sh` (죽었으면 `--restore`) | `cilium-lab-fault` | 오퍼레이터 복제본 0으로, 파드 하나 | 격리 VM |
| LAB-04-E9 | `bash week04/e9-agent-down.sh` (죽었으면 `--restore`) | `cilium-lab-fault` | cilium DaemonSet nodeSelector 변경, 파드 셋 | 격리 VM, 남는 칸 4개 이상 |
| LAB-04-E10 | `bash week04/e10-cidr-conflict.sh [CIDR ...]` | 격리 VM(기본 VM도 읽기만이라 가능) | 없음(읽기 전용) | 없음 |
| LAB-04-E11 | `bash week04/e11-monitoring.sh` | 격리 VM(기본 VM도 읽기만이라 가능) | 없음(읽기 전용) | 에이전트 지표는 켠 경우만 |
| LAB-04-E5 | `bash week04/cleanup.sh` | 격리 VM과 기본 VM(노드 수 무관) | 삭제. E8/E9 복구 기록이 있으면 먼저 복구하고, 항목 하나가 실패해도 끝까지 가며 종료 코드 1 | 없음 |

스크립트마다 `step` 제목과 `OBSERVED`(그 실행에서 읽은 값), `관측`(관측값을 나열한 줄)을 낸다. 비교 문장은 내지 않으며 해석은 읽는 사람이 한다. 환경 변수는 E2의 `REPLICAS`(기본 10, 2~20)와 E3의 `STEPS`(기본 `"10 30 31 40"`)가 있다.

## 3. 실습 설계

| | E1 | E2 | E3 | E4 |
| --- | --- | --- | --- | --- |
| 질문 | 이 VM의 PodCIDR는 어느 객체에 적혀 있나 | /29니까 파드가 정확히 8개 뜰까 | `needed`가 늘면 `allocated`에 /27이 붙나 | 파드 어노테이션이 네임스페이스 어노테이션을 이기나 |
| 대조군 | 같은 값을 읽는 두 객체(`Node`, `CiliumNode`)를 나란히 읽는다 | 복제본 1개(여유 안). 선택: 기본 VM(/24)에서 같은 복제본 | 복제본 10(첫 단계)과 풀 `default`의 `requested` | `control` 파드(파드 어노테이션 없음) |
| 바꿀 변수 1개 | 없음(읽기 전용) | 복제본 수 1 -> 10 | 복제본 수(10, 30, 31, 40) | 파드 어노테이션 유무 |
| 관찰 위치 | `cilium config view`, `CiliumNode`, `Node`, `operator-status`, 에이전트 `IPAM` 줄 | 에이전트 `IPv4: n/m`, `Allocated addresses`, 파드 `podIP`, `FailedCreatePodSandBox` 이벤트 | `CiliumNode`의 `spec.ipam.pools.requested`, `allocated`, `status.ipam.operator-status` | 두 파드의 `status.podIP`, `CiliumPodIPPool`의 CIDR |
| 읽을 곳 | `n/m`의 m과 객체별 값 | 멈춘 파드와 할당 실패 이벤트가 있는 파드의 수, `n`, `m` | 복제본 수별 `allocated` /27 개수 | 두 파드의 IP가 각 풀 CIDR 안인지 밖인지(`ip_in_cidr`) |
| 정리 | 없음 | `cleanup.sh`, VM 삭제(Mac) | `cleanup.sh`(E4 이어서 하면 나중에), VM 삭제 | `cleanup.sh`, VM 삭제 |

### 새 실습의 설계 (E6~E11)

| | E6 (LAB 03) | E8 (LAB 06) | E9 (LAB 07) | E7, E10, E11 |
| --- | --- | --- | --- | --- |
| 질문 | 파드를 지우면 IP가 반환되나 | 오퍼레이터가 없어도 새 파드가 IP를 받나 | 에이전트가 없을 때 기존, 새, 삭제 파드는 | 새 노드의 CIDR, 풀 충돌, 사용률 |
| 대조군 | 기준선 n0 | 오퍼레이터가 있을 때의 같은 값(기준선) | 에이전트가 있을 때의 ad-a, ad-c 통신 | before 스냅샷, 인자 없는 기본 풀 |
| 바꿀 변수 1개 | 파드 1개 생성과 삭제 | 오퍼레이터 복제본 1 -> 0 | 에이전트 DaemonSet 파드 내림 | 없음(읽기) |
| 정리 | `cleanup.sh` | EXIT 트랩이 기록한 복제본 수로 복구(UID 확인), `--restore`, `cleanup.sh` | EXIT 트랩이 nodeSelector 키 제거(UID 확인), `--restore`, `cleanup.sh` | 없음 |

### LAB 04: Worker를 추가하면 CIDR은 어떻게 붙나 (절차의 뼈대)

노드가 둘 이상 필요해 스크립트는 읽기 전용 비교(E7)만 둔다. 순서는 다음과 같다.

1. 격리 서버 VM(`cilium-lab-fault`)에서 `bash week04/e7-worker-cidr.sh before`.
2. 서버의 6443 포트에 닿는 두 번째 VM을 만들어 k3s 에이전트로 조인한다. 이 저장소에는 에이전트 노드용 VM 정의가 없고 Lima VM 사이 네트워크 구성은 확인한 적이 없다. 조인 절차는 k3s 문서를 따른다.
3. 새 노드가 Ready이고 Cilium 에이전트가 Running인 뒤 `bash week04/e7-worker-cidr.sh after`.
4. 정리: 두 번째 VM을 `limactl delete -f`로 지운다. 서버의 `Node` 객체 정리는 사용자가 확인한다.

`after`는 새 노드의 PodCIDR와 겹침 건수를 `관측` 줄로 나열한다. 해석은 읽는 사람이 한다.

### LAB 09: CIDR 충돌과 라우팅 장애 (선택, 점검은 E10, 충돌 만들기는 절차만)

`e10-cidr-conflict.sh`는 풀 CIDR를 이 VM의 주소, 경로, 인자로 준 대역과 비교만 한다. 충돌을 일부러 만드는 단계(풀 안의 한 대역을 다른 인터페이스로 향하게 하는 경로 추가)는 스크립트로 두지 않았다. 격리 VM에서 `ip route` 출력을 먼저 저장하고, 추가한 경로를 반드시 지운 뒤 출력이 같은지 확인한다. 실행한 적이 없다(NOT RUN).

## 혼자 해보기

### CIDR 계산 워크시트

클러스터 없이 푼다. 표를 먼저 손으로 채운 뒤 `bash week04/cidr-worksheet.sh`로 맞춰 본다.

| CIDR | 총 주소 수 | Cilium 기본 사용 가능(총 - 2) | 점유(router, health, 시스템 파드) | 파드에 남는 칸 |
| --- | --- | --- | --- | --- |
| 10.0.84.8/29 | | | 4 | |
| 10.0.42.0/28 | | | 4 | |
| 10.10.0.0/27 | | | 0 | |
| 10.42.0.0/24 | | | 6 | |

`점유`는 연습용 가정이다. E2에서는 에이전트의 `IPv4: n/m`에서 읽은 실제 n이 이 칸을 대신한다.

### 예측 기록 (E2 실행 전)

문제: 풀 `10.0.84.0/28`에서 노드가 `10.0.84.8/29`를 받았다. 복제본 10개 nginx를 올리면 몇 개가 IP를 받을까? 아래를 먼저 적는다.

- 내 예측: __개 (근거: 총 주소 __ - 예약 __ - 점유 __)
- 이 예측이 틀렸다면 가장 먼저 의심할 점:
- 멈춘 파드의 원인을 정하려면 확인할 것 두 가지:

### Pod 삭제 전후 반환 기록 (E2에서 채운다)

`e2-pool-exhaustion.sh`가 마지막 단계에서 복제본을 0으로 줄이며 전후 출력을 낸다. 아래 표에 옮겨 적는다.

| 시점 | 복제본 | IPAM 줄 n/m | Allocated addresses에서 nginx 칸 수 | IP를 받은 nginx 파드 | 비고 |
| --- | --- | --- | --- | --- | --- |
| 기준선(변수 변경 전) | 0 | | 0 | 0 | n0 |
| 대조군 | 1 | | | | |
| 변수 변경 후 | 10 | | | | 멈춘 파드 수 |
| 줄인 직후 | 0 | | | | 반환이 비동기일 수 있다 |
| 90초 뒤 | 0 | | | | `관측` 줄의 n2 |

## 결과 읽기

### IP 부족 진단표

`ContainerCreating`만으로 원인을 정하지 않는다. 이벤트와 할당 실패를 같은 파드에서 맞춘다.

| 관찰 | 먼저 확인 | 이 신호가 있으면 | 아직 확정하지 못하는 것 |
| --- | --- | --- | --- |
| 파드가 `ContainerCreating` | `kubectl describe pod`의 Events | `FailedCreatePodSandBox` 메시지에 `unable to allocate IP`가 있으면 IP 할당 실패 | 이미지를 받는 중인 파드와 구분하려면 이벤트 시각을 본다 |
| `IPv4: n/m`에서 n == m | 에이전트 `cilium-dbg status` | 그 노드의 PodCIDR가 가득 찬 노드 층 | 조회 시점의 값이다. 멈춘 파드의 실패 원인은 이벤트로 따로 맞춘다 |
| `operator-status`에 `allocator full` | `kubectl get ciliumnode`의 `status.ipam.operator-status` | 풀 층 소진(새 노드가 PodCIDR를 못 받는다) | 신호가 없어도 소진을 배제하지 못한다(시작 중 배정 보류) |
| 에이전트가 시작에서 대기 | `Node`, `CiliumNode`의 PodCIDR가 비어 있는지 | Host Scope는 `Node`, Cluster Scope는 `CiliumNode`에 값이 없다 | 값을 쓰는 주체(컨트롤러 매니저, 오퍼레이터)의 로그를 따로 본다 |
| `requested` > `allocated` (Multi-Pool) | `spec.ipam.pools`, 오퍼레이터 오류 필드 | 오퍼레이터의 배정을 기다리는 상태 | 풀 CIDR 소진인지 선택 실패인지는 이벤트와 로그로 가른다 |
| 파드의 IP가 다른 풀의 대역 | 파드와 네임스페이스의 `ipam.cilium.io/ip-pool` | 파드 어노테이션이 먼저 읽힌다(E4) | 어노테이션은 파드를 만들 때만 읽힌다. 이미 받은 IP는 바뀌지 않는다 |

### 출력 읽기

| 출력에서 볼 것 | 읽는 법 |
| --- | --- |
| `OBSERVED` 줄 | 이 실행에서 읽은 값이다. 값과 함께 어느 VM, 어느 시각인지 적는다 |
| `관측` 줄 | 관측값을 나열한 줄이다(예: `n0=.. n1=.. n2=..`). 비교와 해석은 읽는 사람이 한다 |
| `중단` 줄 | 가드가 막은 이유다. Cilium이 없거나 Ready가 아니거나 ipam 모드가 다를 때도 여기서 멈춘다 |

## 함께 토론하기

1. 풀이 `/29`이면 파드가 정확히 8개 뜨지 않는 이유를 숫자 3개(총 주소, 예약, 점유)로 설명해 보자.
2. `IPv4: 6/6`이 보이면 고갈이라고 말해도 될까? 반대로 멈춘 파드가 있는데 `n < m`이면 무엇을 의심할까?
3. 노드 층과 풀 층 중 알림을 먼저 걸 곳은 어디이고 어떤 지표나 필드를 쓸까?
4. 노드 몫 /24와 /29의 트레이드오프를 노드당 파드 수, 클러스터 노드 수, 풀 크기로 말해 보자.
5. 파드 어노테이션이 네임스페이스 어노테이션을 이긴다면 풀 선택을 테넌트 격리에 쓸 수 있을까? 어떤 장치가 따로 필요할까?
6. 풀 후보의 CIDR 겹침을 설치 전에 자동으로 점검한다면 무엇과 비교해야 할까(노드 주소, 경로, 앞으로 배정될 풀 목록 전체)?

## 정답과 해설

아래는 계산과 소스를 읽고 정리한 해설이고 이 저장소에서 실행한 결과가 아니다. 실행 결과가 해설과 다르면 그 차이가 결과이며 바로 원인을 확정하지 않는다.

1. 워크시트: /29는 8개, /28은 16개, /27은 32개, /24는 256개다. Cilium 기본은 각각 6, 14, 30, 254다(첫 주소와 끝 주소 제외). 점유를 뺀 칸은 2, 10, 30, 248이다.
2. `/29`에서 파드가 8개 뜨지 않는 이유: 8은 주소 총수다. 사용 가능 수는 8 - 2 = 6이고, router, 켜진 경우의 health와 ingress, 시스템 파드가 같은 칸을 쓴다. 실제로 뜨는 nginx 수는 `m - n0`이며, 숫자 하나로 일반화하지 않는다.
3. `6/6`이어도 고갈의 증거는 아니다. `n == m`은 조회 시점의 점유일 뿐이다. 멈춘 파드와 할당 실패 이벤트를 파드 이름으로 맞추는 것이 근거다. `n < m`인데 멈췄다면 이미지, 라우트가 PodCIDR를 가리는 경우, CNI 오류를 이벤트와 로그로 본다.
4. 반환: 파드를 지우면 CNI 삭제 호출 뒤 할당기가 칸을 돌려준다. `n`이 기준선 `n0`으로 돌아오는지가 반환 기록이다. 비동기이므로 직후 값만으로 실패라고 하지 않는다.
5. E3: 사전 할당이 없는 `acme-pool`의 `needed`는 사용 중과 대기 중 수와 같다(문서의 계산식). 블록당 30개면 30에서 /27 하나, 31에서 둘이다. 30에서 이미 둘이면 `allowFirstIP`, `allowLastIP`나 `needed`의 해석이 다른 것이다.
6. E4: 풀 선택은 파드 어노테이션, 네임스페이스 어노테이션, 풀의 셀렉터, `default` 순이다(v1.20.5 소스). 이것은 주소를 고르는 규칙이지 격리가 아니다. 통신 허용은 네트워크 정책이 정하며 12주차에서 다룬다.

## 정리

```bash
bash week04/cleanup.sh    # 이 실습의 소유자 표시가 있는 파드, 워크로드, 네임스페이스, 풀만 지운다. Cilium은 지우지 않는다
```

본문이나 이 README의 "스크립트 없이" 명령으로 직접 만든 객체(같은 이름의 nginx, `acme-corp`, `acme-pool`, `foobar-pool`, `override` 등)에는 소유 표시가 없어 `cleanup.sh`가 지우지 않고, 같은 이름을 쓰는 스크립트도 "기존 객체의 실습 소유권 불일치"로 거부한다. 스크립트와 섞어 쓰지 않고, 직접 만든 것은 `kubectl delete`로 따로 지운다.

일회용 VM은 Mac에서 `limactl delete -f cilium-lab-ipam29`, `limactl delete -f cilium-lab-mpool`로 지운다. VM 안의 상태와 증적도 함께 없어지므로 필요한 출력은 먼저 옮긴다. 기본 `cilium-lab`은 다시 `limactl start cilium-lab`으로 켠다. 네임스페이스는 이 실습 전용이어야 한다. `acme-corp`, `w04-ipam`에 직접 만든 객체는 네임스페이스 삭제로 함께 지워진다.

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1 | `week04/e1-podcidr.sh` | `cilium config view`, `CiliumNode`의 `podCIDRs`, `Node`의 값, `operator-status`, `IPv4: n/m` |
| 2 | `week04/e2-install-small-pool.sh` | `kubectl get pods -A -o wide`와 IPv4 줄(분모 6) |
| 3 | `week04/e2-pool-exhaustion.sh` | 복제본 10개 뒤 파드 목록, 이벤트, IPAM 줄, 관측 요약 |
| 4 | `week04/e3-multipool-needed.sh` | 복제본 10의 `spec.ipam.pools` |
| 5 | `week04/e3-multipool-needed.sh` | 복제본 30, 31, 40의 `allocated` /27 개수 |
| 6 | `week04/e4-annotation-override.sh` | `control`과 `override`의 IP와 풀 CIDR |
| 7(선택) | `week04/e2-pool-exhaustion.sh` | 반환 기록(전후 IPAM 줄) |

## 검증 상태

| 항목 | 상태 | 비고 |
| --- | --- | --- |
| E1 `e1-podcidr.sh` | NOT RUN | |
| E2 `e2-install-small-pool.sh`, `e2-pool-exhaustion.sh` | NOT RUN | 격리 VM에서 `installCilium=false` VM에 `--set` 덧붙인 helm install은 검증 기록이 없다 |
| E3 `e3-install-multipool.sh`, `e3-multipool-needed.sh` | NOT RUN | VXLAN 터널에서 Multi-Pool 할당은 문서 지원표만 확인했다 |
| E4 `e4-annotation-override.sh` | NOT RUN | |
| E5 `cleanup.sh` | NOT RUN | 2026-12-20에 새 파드 이름(ip-release, op-down, ad-a, ad-b, ad-c) 삭제 줄을 더했다 |
| E6 `e6-pod-release.sh`, E8 `e8-operator-down.sh`, E9 `e9-agent-down.sh` | NOT RUN | 새 스크립트. 가드와 EXIT 트랩 동작도 실행한 적 없다. 라벨(`io.cilium/app=operator`, `k8s-app=cilium`)과 대기열 경로는 차트와 소스 기준이고 확인이 필요하다 |
| E7 `e7-worker-cidr.sh`, E10 `e10-cidr-conflict.sh`, E11 `e11-monitoring.sh` | NOT RUN | 읽기 전용. Worker 추가 방법과 `cilium-dbg metrics list` 지원은 확인하지 못했다 |
| `cilium-lab-fault` VM 생성 | 사용자 실행 중 | 2026-12-20에 사용자가 처음 만들었다. 이 VM에서 Cilium이 없어 `e6`이 멈췄고 가드에 설치 여부 검사를 추가했다(합성 시험으로만 확인, 이 VM에서 다시 돌려 보지 못했다) |
| 가드의 기본 VM 거부 동작 | NOT RUN | VM이 필요하다 |
| `bash -n` (스크립트 14개와 `guard.sh`) | STATIC ONLY | 2026-12-20 통과(E6~E11과 수정한 E1, cleanup, guard 포함, 검수 반영 뒤 다시 통과) |
| 복구 구조(상태 파일, UID 비교, `--restore`, SIGPIPE에서의 EXIT 트랩) | STATIC ONLY | 가짜 `lab_kube`와 바로 닫히는 파이프로 Mac의 bash 5.3에서 확인했다(UID 불일치, patch 실패, 복구 확인 실패는 종료 코드 1이고 기록 유지, 성공은 기록 삭제). VM의 bash, 실제 kubectl, Ctrl-C 경로는 확인하지 못했다 |
| E10의 Cilium 인터페이스 제외와 CIDR 검증, `ipam_line` 파싱 | STATIC ONLY | 합성 `ip` 출력과 가짜 입력으로 확인했다. 실제 VM 출력은 확인하지 못했다 |
| Cilium 사전 검사(`require_cilium_ready`), `agent_ipam`/`ipam_line` 실패 메시지 | STATIC ONLY | 가짜 `lab_kube`로 DaemonSet 없음, 파드 NotReady, ipam 모드 불일치, 정상, IPAM 줄 없음과 형식 불일치를 시험했다(메시지와 종료 코드 1). 실제 VM에서는 돌리지 못했다 |
| `shellcheck` | NOT RUN | 개발 Mac에 설치돼 있지 않았다 |
| 매니페스트 7개 YAML 파싱(`ruby` `YAML.load_stream`) | STATIC ONLY | 2026-12-19 통과. 스키마와 CRD 적용 검사는 하지 않았다 |
| `cidr-worksheet.sh` 산술, `cidr_overlaps`, `ip_in_cidr` | STATIC ONLY | Mac에서 클러스터 없이 계산만 실행했다 |
| `jq` 필터(`needed`, `allocated` 개수) | STATIC ONLY | 직접 만든 샘플 JSON에서만 확인했다. 실제 `CiliumNode` 출력과의 일치는 확인하지 못했다 |

STATIC ONLY는 클러스터 없이 구문과 합성 입력으로만 확인했다는 뜻이다.
