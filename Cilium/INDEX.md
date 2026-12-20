# Cilium 실습 공통 색인

주차 사이에서 공유하는 자료의 색인이다. 근거는 `README.md`, `LABS.md`, `common/README.md`, `vm/*.yaml`, `weekNN/kind.yaml`, 각 주차 README이다. 읽지 않았거나 확인하지 못한 값은 '미확인'이다. 실행 상태는 모든 환경, 스크립트, 정리가 NOT RUN이다.

환경 A~E는 작업 지시서의 정의를 따른다: A 기본(단일 노드 k3s), B 다중 노드, C 다중 클러스터, D 외부 통신(외부 클라이언트·FRR), E 독립 변경 실험(초기화 가능한 실습 전용 클러스터). 한 주차가 여러 환경에 걸칠 수 있다. 저장소 구현 사실(kind 노드 수 등)은 각 행에 적었다.

## 1. 환경 A~E 비교

| 환경 | 목적 | 필요 자원 | 아키텍처 | 설정 변경 | 정리 위치 |
| --- | --- | --- | --- | --- | --- |
| A. cilium-lab | 기본 실습(파일럿 주차) | Lima VM 4 CPU, 8GiB, 40GiB. Apple Silicon | Ubuntu 26.04 arm64 VM 한 대에 k3s v1.36.7+k3s1 단일 노드, Cilium 1.20.5, VXLAN, KPR, cluster-pool 10.42.0.0/16(/24), Hubble Relay 끔 | 읽기 중심. 5주차는 Pod 생성(이미지 digest 고정), 12주차는 네임스페이스·정책 생성. Helm 값 변경은 `lab_change_helm`/`lab_restore_helm`으로 복구 | 주차별 `cleanup.sh`(week03·04·05·06·12). 4주차 E2~E4, E6~E11은 일회용 VM에서만 쓰고 `cleanup.sh`와 `--restore`로 복구. VM 삭제는 `limactl delete -f cilium-lab` |
| B. 다중 노드 | 노드 간 비교(5·6·7·8·11·14·16주차) | 책 VM `cilium-book` 8 CPU, 24GiB, 100GiB(지시서 기준), Docker, kind | 기존 kind 구성: 3노드(7·10·13·14·15·16주차 kind.yaml), 5노드(8·11주차: control-plane 1 + worker 4). 노드 이미지 kindest/node v1.33.4. 다중 k3s는 구현·비교 검증 전이므로 지원으로 표기하지 않는다 | 주차별로 Helm 값을 바꾼다. 3장 참고 | 주차 `cleanup.sh`, `common/kind/down.sh`. 설정 변경 실습은 한 클러스터에서 하나씩 |
| C. 다중 클러스터 | 9주차 Cluster Mesh | 책 VM. 클러스터마다 3노드. blue는 여유 시 | red(id 1, 10.1.0.0/16), green(id 2, 10.2.0.0/16), blue(id 3, 10.3.0.0/16). red·green 최소 구성과 blue 포함 구성을 구분한다 | 메시 연결, CA 공유 등(e3, e4의 Helm 값은 cleanup.sh가 되돌리지 않음) | `week09/down.sh`(생성 기록의 노드 ID가 맞을 때만), `week09/cleanup.sh`(소유 표시와 UID가 맞는 e5·e7 리소스만). 다른 주차 클러스터는 먼저 지운다 |
| D. 외부 통신 | 7·10·11주차 외부 클라이언트, 테스트 서버, FRR | 책 VM(kind) 또는 A + 외부 노드 역할 컨테이너·VM. 클러스터 외부, VM 외부, 실제 인터넷을 구분한다 | 10주차 FRR 10.3.1 `w10-frr`(`week10/frr/`, ASN 64512 iBGP)와 클라이언트 `w10-client`, 8주차 FRR(`week08/frr/`). 구성 세부는 미확인 | L2 Announcement, BGP, Egress 정책 등 | 주차 `cleanup.sh` |
| E. 독립 변경 실험 | 4주차 풀 고갈, 6주차 KPR·Agent 변경, 13주차 시험 CA, 16주차 업그레이드 | 초기화 가능한 실습 전용 클러스터. 기본 cilium-lab에서는 하지 않는다 | 해당 주차 구현 시 정의(현재 대부분 미구현) | 클러스터 설정을 바꾼다 | 실습 전용 클러스터 삭제 후 재생성 |

공통: 책 VM의 코드 마운트는 쓰기 가능이고, A의 코드 마운트는 읽기 전용이다. 버전 고정은 `common/kind/env.sh`에 있다(Cilium 1.20.5, Cilium CLI v0.20.3, Hubble v1.20.5, kind v0.30.0, kubectl v1.33.4, Helm v3.19.0). 16주차만 1.19.11로 시작해 1.20.5로 올렸다 되돌린다.

## 2. 주차별 환경 매핑

| 주차 | 환경 | 실습 있음 | 근거 |
| --- | --- | --- | --- |
| 2 | A | 있음(e3) | week02/README.md |
| 3 | A, 확장은 kind(단일 클러스터, `week03/extra`) | 있음 | week03/README.md |
| 4 | A(E1, E7, E10, E11), E(E2~E4, E6, E8, E9: `cilium-lab-ipam29`, `cilium-lab-mpool`, `cilium-lab-fault` 일회용 VM) | 있음(e1~e4, e6~e11, 지시서 LAB 01~10 대응) | week04/README.md |
| 5 | A(E1~E6, E8), B(kind 3노드, E7·E9, `week05/extra`) | 있음(e1~e6, e8, extra e7·e9) | week05/README.md, LABS.md |
| 6 | A(E1~E8, 06B-E1), E(E9, E10, 06B-E2). 목표였던 B(원격 노드 백엔드)는 이 폴더에 없다 | 있음(e1~e4, e9, e10, cleanup, part2/) | week06/README.md, LABS.md |
| 7 | B, D | 있음(e1~e10, x1, 가드 guard.sh, 정리 cleanup.sh) | week07/README.md, kind.yaml |
| 8 | B(5노드), D(x3의 FRR 컨테이너) | 있음(e1~e4, x1~x4, cleanup.sh, guard.sh). LABS.md에 LAB-08-E1~E4, X1~X4로 등록 | week08/README.md, kind.yaml, guard.sh |
| 9 | C | 있음(up, e1~e8, cleanup, down, guard.sh). LABS.md에 LAB-09-E0~E9로 등록. 본문 순서는 e8 다음 e7 | week09/README.md, kind.yaml, guard.sh |
| 10 | B(kind 3노드), D(클러스터 밖 컨테이너 `w10-client`, `w10-frr`, Docker Hub, quay.io, `helm.cilium.io`에서 받기) | 있음(LAB-10-E1~E9, cleanup, guard.sh) | week10/README.md, LABS.md |
| 11 | B(kind 5노드), D(echo 컨테이너, 보조 IP) | 있음(e1~e8, cleanup.sh, guard.sh). 블로그 순서 E4, E1, E2, E5, E6, E3, E7, E8 | week11/README.md, kind.yaml, LABS.md |
| 12 | A(k3s, 앞 글과 2편), B(kind 3노드, 책 확장 `week12/extra`) | 있음(LAB-12-E1~E7, LAB-12B-E1~E3, 확장 E8~E15, cleanup, guard.sh, redact.sh). 본문 순서는 E1, E2, E3, E7, E4, E5, E6. 로그 공유 전 마스킹 절차는 README | week12/README.md, week12/extra/README.md, LABS.md |
| 13 | B, D(이미지, 외부 사이트, cert-manager와 trust-manager OCI 차트) | 있음(e1~e4, e6~e8, cleanup.sh, guard.sh). LABS.md에 LAB-13-E1~E8로 등록(E5=cleanup.sh). 본문 순서는 1편 E1, E2, E6, E3, E4, E8, 2편 E7 | week13/README.md, kind.yaml, guard.sh, LABS.md |
| 14 | B | 있음(e1~e4, cleanup.sh, guard.sh, mask.sh). LABS.md에 LAB-14-E1~E5로 등록(E5=cleanup.sh). 본문 순서는 E1, E2, E3, E5, E4 | week14/README.md, kind.yaml, guard.sh |
| 15 | B, D(인터넷 접속: example.com, 이미지. 클러스터 밖 컨테이너 없음) | 있음(LAB-15-E1~E8, cleanup.sh, guard.sh, mask.sh). 블로그 순서 E1, E2, E6, E3, E4, E8, E7, E5. LABS.md에 등록 | week15/README.md, kind.yaml, LABS.md |
| 16 | B, E(독립 변경, 버전 두 개) | 있음(e1~e8, b-e1~e3, c-e0~e4, cleanup, recover) | week16/README.md, kind.yaml |

## 3. 기본, 확장, 관찰 전용

- 기본(환경 A, 블로그 파일럿): 2, 3, 4, 5, 12주차. LABS.md에 등록된 실행 파일이 있다.
- 확장(환경 B~E, 책 시연 kind 예제): 3·5·12주차의 `extra`, 7~11, 13~16주차. LABS.md에 등록되지 않았다. 설정 변경이 있는 대표 사례는 다음과 같다(각 README 기준, 동작은 미확인).
  - 8주차: 각 스크립트가 바꾼 Helm 값과 리소스를 끝에서 되돌린다. 리소스는 소유 표시와 UID, 컨테이너(`w8-frr`, `w8-client`)는 소유 라벨과 ID가 맞을 때만 지우고, 끊긴 뒤에는 `week08/cleanup.sh`를 쓴다(정적 검사만, 동작은 미확인).
  - 14주차: e2에서 암호화를 켜고, e4는 끈 상태에서 시작하므로 `cleanup.sh`(LAB-14-E5)를 사이에 둔다. e4의 pcap과 hex 덤프는 증적 폴더에 남고 공유 금지이며, 공유할 로그는 `week14/mask.sh`로 마스킹한다(정적 검사만, 동작은 미확인).
  - 15주차: e2(Relay), e5(메트릭), e8(가림과 Exporter, 에이전트 재시작)이 Helm 값을 바꾸고, e5·e8은 끝에서, 나머지는 `cleanup.sh`가 되돌린다. 플로우 출력은 `mask.sh`로 IP와 값을 가려 증적 로그에 남긴다.
  - 16주차: 업그레이드, 롤백으로 버전이 바뀐다(1.19.11, 1.20.5). 변경 전 값과 CRD 스냅샷은 VM의 상태 폴더에 남고, 복구는 `week16/recover.sh`나 `e8-rollback.sh`다.
  - 13주차: `cleanup.sh`(LAB-13-E5)가 소유 표시가 있는 객체만 지우며 시험 CA, 인증서, cert-manager까지 지운다. e7은 시험 CA와 Secret 값을 출력하지 않고, e7과 cleanup.sh는 증적 로그의 PEM 시작 줄을 파일 이름만 경고한다(공유 전 처리는 week13/README.md, 정적 검사만, 동작은 미확인). e2~e4, e6~e8은 외부 접속이 필요하다.
- 관찰 전용: 환경 없이 읽는 독자(익명 출력·그림만). 현재 이 분류인 주차는 확인하지 못했다(6주차는 week06에 스크립트를 두었다). 나머지 주차의 익명 출력 제공 여부는 미확인.

## 4. 증상별 찾아보기

| 증상 | 가리키는 곳 |
| --- | --- |
| VM이 안 뜬다, k3s·Cilium가 준비되지 않는다 | [common/README.md](common/README.md)의 doctor, `/var/log/cloud-init-output.log`, `journalctl -u k3s` |
| 다른 위치에 clone했다 | [common/README.md](common/README.md)의 마운트 옵션 |
| Cilium 설치 전 상태를 보고 싶다 | [week03/README.md](week03/README.md) |
| 4주차 PodCIDR, CiliumNode 확인 | [week04/README.md](week04/README.md) |
| Pod 생성 후 ImagePullBackOff | [week05/README.md](week05/README.md), [week12/README.md](week12/README.md) |
| 정책 적용 뒤 포트가 막혔는지 확인 | [week12/README.md](week12/README.md) |
| Ingress 주소 배정, L2 광고 | [week07/README.md](week07/README.md), [week10/README.md](week10/README.md) |
| 성능 기능(XDP, Maglev, DSR) | [week08/README.md](week08/README.md) |
| 클러스터 간 통신, 메시 | [week09/README.md](week09/README.md) |
| 외부 서버에 보이는 출발지 IP | [week11/README.md](week11/README.md) |
| L7·FQDN·TLS 정책 | [week13/README.md](week13/README.md) |
| 노드 간 암호화 | [week14/README.md](week14/README.md) |
| 흐름 관찰, Hubble | [week15/README.md](week15/README.md) |
| 업그레이드, 롤백 | [week16/README.md](week16/README.md) |
| 이전 증상 항목 | (빈 칸, 이후 추가) |

## 5. 용어사전(최소판)

| 용어 | 뜻 |
| --- | --- |
| Pod | 쿠버네티스에서 함께 배치되는 컨테이너 묶음. 클러스터 안에서 자기 IP를 가진다. |
| Service | Pod 집합 앞의 안정적 가상 주소. 이 실습 환경에서는 Cilium의 kube-proxy 대체(KPR)가 처리하는 경우가 있다. |
| Cilium Agent | 각 노드에서 도는 DaemonSet(`ds/cilium`). BPF 프로그램과 맵을 적재하고 노드의 endpoint와 정책을 관리한다. |
| Cilium Operator | 클러스터 단위 컨트롤러. cluster-pool 모드에서 노드별 PodCIDR를 배정한다(4주차 관련). 실습 값은 replicas 1. |
| Identity | 라벨 집합에 붙는 숫자 ID. 정책은 IP가 아니라 identity로 판정한다(12주차). |
| BPF Map | 커널 안의 키·값 저장소. 에이전트와 BPF 프로그램이 정책·연결 정보를 공유한다. |
| Datapath | 패킷이 지나는 경로와 그 위에서 도는 BPF 프로그램, 터널, 라우팅. |
| Node 대 노드 | `Node`(대문자, 코드 서식)는 쿠버네티스 리소스, 노드는 그 리소스가 가리키는 머신 또는 VM이다. `CiliumNode`는 Cilium이 별도로 관리하는 리소스다. |
| Endpoint / EndpointSlice / CiliumEndpoint | Endpoint는 Cilium 안에서 한 Pod 등에 대응하는 단위(에이전트가 관리). EndpointSlice는 쿠버네티스가 Service 뒤의 주소를 나열하는 리소스. CiliumEndpoint는 Cilium 에이전트가 endpoint 정보를 API에 노출하는 CRD다. 셋은 같은 대상이 아니다. |

용어의 정의는 이 색인 작성자의 요약이며 공식 문서와의 대조는 하지 않았다(미확인).

## 6. 상태

모든 환경, doctor, 주차 실습과 정리 스크립트는 NOT RUN이다(README.md 기준). 주차별 진행 상태는 document 저장소의 `study/cilium/_review/PROGRESS-4-16.md`에 있다.
