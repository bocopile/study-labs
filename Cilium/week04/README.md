# 4주차: IP Address Management (책 4장)

파드 IP는 누가 나눠 주는지, 풀이 모자라면 어디를 보는지를 직접 확인한다. 본문은 블로그의 4주차 글(Cilium Up & Running 4장)이다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN이다. 표의 예상 값은 계산이나 소스에서 나온 EXPECTED이고 실행 결과가 아니다.

## 선행 조건

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| Kubernetes | k3s v1.36.7+k3s1, 노드 1대(Kubernetes v1.36.7). `common/lib.sh`의 `LAB_K3S_VERSION`과 `vm/cilium-lab.yaml`이 같은 값을 쓴다 |
| VM | E1은 기본 `cilium-lab`. E2는 `cilium-lab-ipam29`, E3와 E4는 `cilium-lab-mpool`(일회용, `installCilium=false`로 생성) |
| 호스트 | Apple Silicon Mac, Lima 2.x. VM마다 메모리 8GiB를 쓰므로 한 번에 하나만 켠다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있다 |

[3주차](../week03/README.md)에서 기본 VM을 만든 상태에서 시작한다. 블로그 본문에서 인용한 Kubernetes 소스(v1.34.0, v1.37.2)와 실습 VM의 Kubernetes(v1.36.7)는 버전이 다르다. 확인한 범위는 블로그와 자료 대장에 적었다.

## 1. VM 준비 (Mac, `study-labs` 루트)

E1은 3주차의 `cilium-lab`을 그대로 쓴다. 꺼져 있으면 `limactl start cilium-lab` 뒤 `limactl shell cilium-lab`로 들어간다.

E2~E4는 Cilium 설치 값(노드 PodCIDR 크기, IPAM 모드)을 바꾸므로 **기본 `cilium-lab`에서 실행하지 않는다.** 설치 값은 설치 뒤에 바꿀 수 없어서(풀 마스크 변경 불가, 모드 변경은 새 클러스터 권장) 별도 VM을 만든다. E2는 아래 VM이 필요하다.

```bash
limactl list                      # 같은 이름이 있으면 멈추고 무엇인지 확인한다. 스크립트는 VM을 지우지 않는다
limactl stop cilium-lab           # 메모리 때문에 끈다. 이미 꺼져 있으면 건너뛴다
limactl start --name=cilium-lab-ipam29 --tty=false --param installCilium=false Cilium/vm/cilium-lab.yaml
limactl shell cilium-lab-ipam29
```

E3와 E4는 같은 방법으로 `cilium-lab-mpool`을 만든다. E2 VM은 E3 전에 `limactl delete -f cilium-lab-ipam29`로 지운다(VM 안의 상태와 증적이 함께 없어진다). clone 위치가 `~/IdeaProjects/study-labs`가 아니면 [기본 환경 안내](../common/README.md)의 마운트 옵션을 함께 준다.

가드는 스크립트 안에 있다.

- `week04/guard.sh`의 `require_isolated_context`가 호스트 이름(`lima-cilium-lab-ipam29`, `lima-cilium-lab-mpool`), kubeconfig, context, 단일 노드와 k3s 버전을 확인한다. 이름이 다르면 실행을 거부한다.
- 기본 `cilium-lab`(`lima-cilium-lab`)에서는 설치 스크립트(`e2-install-small-pool.sh`, `e3-install-multipool.sh`)와 E3, E4가 항상 거부된다.
- `e2-pool-exhaustion.sh`만 대조군으로 기본 VM에서 돌릴 수 있고, `LAB04_BASE_VM_CONTROL=yes`를 명시해야 한다. 이때도 설치 값은 바꾸지 않고 여유가 `REPLICAS`보다 큰 경우에만 진행한다.
- 객체는 `cilium-w04` 소유자 표시로 만들고 지운다(`common/ownership.sh`). 표시 없는 같은 이름의 객체는 건드리지 않는다.

## 2. 실행 순서 (VM 안)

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
| LAB-04-E5 | `bash week04/cleanup.sh` | 세 VM 모두 | 삭제 | 없음 |

스크립트마다 `step` 제목, `OBSERVED`(그 실행의 출력), `EXPECTED`(계산값), `판정` 줄을 낸다. `EXPECTED`는 결과가 아니고, `판정`은 그 줄들의 비교일 뿐 원인을 확정하지 않는다. 환경 변수는 E2의 `REPLICAS`(기본 10, 2~20)와 E3의 `STEPS`(기본 `"10 30 31 40"`)가 있다.

## 3. 실습 설계

| | E1 | E2 | E3 | E4 |
| --- | --- | --- | --- | --- |
| 질문 | 이 VM의 PodCIDR는 어느 객체에 적혀 있나 | /29니까 파드가 정확히 8개 뜰까 | `needed`가 늘면 `allocated`에 /27이 붙나 | 파드 어노테이션이 네임스페이스 어노테이션을 이기나 |
| 예상(EXPECTED) | `CiliumNode`의 `podCIDRs`에 `10.42.0.0/16` 안의 /24 하나. `Node`의 `podCIDRs`도 있을 것(k3s 소스 읽기, 추정) | IP를 받는 nginx 파드 수 = min(복제본, m - n0). m은 8 - 2 = 6 | 사용 중이 30이면 /27 하나, 31이면 둘(블록당 30개일 때). 40은 설명과 무관하게 둘 | `override`만 `foobar-pool`(10.30.x.x), `control`은 `acme-pool`(10.20.x.x) |
| 대조군 | 같은 값을 읽는 두 객체(`Node`, `CiliumNode`)를 나란히 읽는다 | 복제본 1개(여유 안). 선택: 기본 VM(/24)에서 같은 복제본 | 복제본 10(첫 단계)과 풀 `default`의 `requested` | `control` 파드(파드 어노테이션 없음) |
| 바꿀 변수 1개 | 없음(읽기 전용) | 복제본 수 1 -> 10 | 복제본 수(10, 30, 31, 40) | 파드 어노테이션 유무 |
| 관찰 위치 | `cilium config view`, `CiliumNode`, `Node`, `operator-status`, 에이전트 `IPAM` 줄 | 에이전트 `IPv4: n/m`, `Allocated addresses`, 파드 `podIP`, `FailedCreatePodSandBox` 이벤트 | `CiliumNode`의 `spec.ipam.pools.requested`, `allocated`, `status.ipam.operator-status` | 두 파드의 `status.podIP`, `CiliumPodIPPool`의 CIDR |
| 판정 근거 | `n/m`의 m이 254이고 객체별 값이 위와 같으면 일치 | 멈춘 파드마다 할당 실패 이벤트가 있고 n == m이면 노드 층 가득 참과 일치. 이벤트가 없으면 원인 미확정 | 30에서 1, 31에서 2면 30개 설명과 일치. 30에서 2면 설명과 다르다. 31에서 1이면 판정 보류 | IP가 각 풀 CIDR에 속하는지(`ip_in_cidr`)로 비교 |
| 정리 | 없음 | `cleanup.sh`, VM 삭제(Mac) | `cleanup.sh`(E4 이어서 하면 나중에), VM 삭제 | `cleanup.sh`, VM 삭제 |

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
| 90초 뒤 | 0 | | | | 판정 줄의 반환 여부 |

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
| 파드가 예상과 다른 대역 | 파드와 네임스페이스의 `ipam.cilium.io/ip-pool` | 파드 어노테이션이 먼저 읽힌다(E4) | 어노테이션은 파드를 만들 때만 읽힌다. 이미 받은 IP는 바뀌지 않는다 |

### 출력 읽기

| 출력에서 볼 것 | 읽는 법 |
| --- | --- |
| `EXPECTED` 줄 | 계산한 기대값이다. 결과로 인용하지 않는다 |
| `OBSERVED` 줄 | 이 실행의 값이다. 값과 함께 어느 VM, 어느 시각인지 적는다 |
| `판정` 줄 | EXPECTED와 OBSERVED의 비교다. `원인 미확정`이나 `판정 보류`는 정상적인 결과이며 이벤트와 로그를 더 읽으라는 뜻이다 |

## 함께 토론하기

1. 풀이 `/29`이면 파드가 정확히 8개 뜨지 않는 이유를 숫자 3개(총 주소, 예약, 점유)로 설명해 보자.
2. `IPv4: 6/6`이 보이면 고갈이라고 말해도 될까? 반대로 멈춘 파드가 있는데 `n < m`이면 무엇을 의심할까?
3. 노드 층과 풀 층 중 알림을 먼저 걸 곳은 어디이고 어떤 지표나 필드를 쓸까?
4. 노드 몫 /24와 /29의 트레이드오프를 노드당 파드 수, 클러스터 노드 수, 풀 크기로 말해 보자.
5. 파드 어노테이션이 네임스페이스 어노테이션을 이긴다면 풀 선택을 테넌트 격리에 쓸 수 있을까? 어떤 장치가 따로 필요할까?
6. 풀 후보의 CIDR 겹침을 설치 전에 자동으로 점검한다면 무엇과 비교해야 할까(노드 주소, 경로, 앞으로 배정될 풀 목록 전체)?

## 정답과 해설

아래는 계산과 소스에서 나온 기대값이고 이 저장소에서 실행한 결과가 아니다. 실행 결과가 다르면 그 차이가 결과이며 바로 원인을 확정하지 않는다.

1. 워크시트: /29는 8개, /28은 16개, /27은 32개, /24는 256개다. Cilium 기본은 각각 6, 14, 30, 254다(첫 주소와 끝 주소 제외). 점유를 뺀 칸은 2, 10, 30, 248이다.
2. `/29`에서 파드가 8개 뜨지 않는 이유: 8은 주소 총수다. 사용 가능 수는 8 - 2 = 6이고, router, 켜진 경우의 health와 ingress, 시스템 파드가 같은 칸을 쓴다. 실제로 뜨는 nginx 수는 `m - n0`이며, 숫자 하나로 일반화하지 않는다.
3. `6/6`이어도 고갈의 증거는 아니다. `n == m`은 조회 시점의 점유일 뿐이다. 멈춘 파드와 할당 실패 이벤트를 파드 이름으로 맞추는 것이 판정 근거다. `n < m`인데 멈췄다면 이미지, 라우트가 PodCIDR를 가리는 경우, CNI 오류를 이벤트와 로그로 본다.
4. 반환: 파드를 지우면 CNI 삭제 호출 뒤 할당기가 칸을 돌려준다. `n`이 기준선 `n0`으로 돌아오는지가 반환 기록의 판정이다. 비동기이므로 직후 값만으로 실패라고 하지 않는다.
5. E3: 사전 할당이 없는 `acme-pool`의 `needed`는 사용 중과 대기 중 수와 같다(문서의 계산식). 블록당 30개면 30에서 /27 하나, 31에서 둘이다. 30에서 이미 둘이면 `allowFirstIP`, `allowLastIP`나 `needed`의 해석이 다른 것이다.
6. E4: 풀 선택은 파드 어노테이션, 네임스페이스 어노테이션, 풀의 셀렉터, `default` 순이다(v1.20.5 소스). 이것은 주소를 고르는 규칙이지 격리가 아니다. 통신 허용은 네트워크 정책이 정하며 12주차에서 다룬다.

## 정리

```bash
bash week04/cleanup.sh    # 이 실습의 소유자 표시가 있는 파드, 워크로드, 네임스페이스, 풀만 지운다. Cilium은 지우지 않는다
```

일회용 VM은 Mac에서 `limactl delete -f cilium-lab-ipam29`, `limactl delete -f cilium-lab-mpool`로 지운다. VM 안의 상태와 증적도 함께 없어지므로 필요한 출력은 먼저 옮긴다. 기본 `cilium-lab`은 다시 `limactl start cilium-lab`으로 켠다. 네임스페이스는 이 실습 전용이어야 한다. `acme-corp`, `w04-ipam`에 직접 만든 객체는 네임스페이스 삭제로 함께 지워진다.

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1 | `week04/e1-podcidr.sh` | `cilium config view`, `CiliumNode`의 `podCIDRs`, `Node`의 값, `operator-status`, `IPv4: n/m` |
| 2 | `week04/e2-install-small-pool.sh` | `kubectl get pods -A -o wide`와 IPv4 줄(분모 6) |
| 3 | `week04/e2-pool-exhaustion.sh` | 복제본 10개 뒤 파드 목록, 이벤트, IPAM 줄, 판정 근거 |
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
| E5 `cleanup.sh` | NOT RUN | |
| 가드의 기본 VM 거부 동작 | NOT RUN | VM이 필요하다 |
| `bash -n` (스크립트 8개와 `guard.sh`) | STATIC ONLY | 2026-12-19 통과 |
| `shellcheck` | NOT RUN | 개발 Mac에 설치돼 있지 않았다 |
| 매니페스트 7개 YAML 파싱(`ruby` `YAML.load_stream`) | STATIC ONLY | 2026-12-19 통과. 스키마와 CRD 적용 검사는 하지 않았다 |
| `cidr-worksheet.sh` 산술, `cidr_overlaps`, `ip_in_cidr` | STATIC ONLY | Mac에서 클러스터 없이 계산만 실행했다 |
| `jq` 필터(`needed`, `allocated` 개수) | STATIC ONLY | 직접 만든 샘플 JSON에서만 확인했다. 실제 `CiliumNode` 출력과의 일치는 미확인 |

`[예상 - 미검증]`과 `EXPECTED`는 실행 결과가 아니다.
