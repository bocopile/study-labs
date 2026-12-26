# 5주차 The Cilium Datapath (책 5장)

같은 노드 Pod 사이 ping이 지나는 장치와 eBPF 프로그램, 터널 모드의 결정 지점을 직접 읽습니다. 본문은 블로그의 5주차 글(Cilium Up & Running 5장)이고 본문의 LAB ID와 아래 표의 ID가 같습니다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN입니다. 스크립트는 `bash -n` 문법 검사만 했고(STATIC ONLY) 출력의 EXPECTED는 소스와 문서에서 나온 예상이지 실행 결과가 아닙니다.

## 선행 조건과 환경

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| 환경 A | `cilium-lab` VM. k3s v1.36.7+k3s1 노드 1대(`common/lib.sh`의 `LAB_K3S_VERSION`, `vm/cilium-lab.yaml`이 같은 값). 라우팅 tunnel(vxlan), kube-proxy replacement 켬 |
| 환경 B | `cilium-book` VM 안의 kind 3노드(Kubernetes v1.33.4, `common/kind/env.sh`). 라우팅 tunnel(vxlan), `bpf.masquerade: false`, cluster-pool 10.42.0.0/16 |
| 소유자 | 두 환경 모두 `cilium-w05`(`LAB_OWNER`). 소유 표시가 없는 같은 이름의 객체는 건드리지 않습니다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있습니다 |
| 이미지 | `nicolaka/netshoot:v0.14@sha256:7f08...d09a2`. `guard.sh`의 `NETSHOOT_IMAGE`와 kind용 `extra/manifests/pods.yaml`이 같은 값입니다. digest는 extra 매니페스트에서 가져왔고 이번에 레지스트리에서 다시 확인하지 않았습니다 |

버전 표기 주의: 공용 `document/study/cilium/lab/README.md`는 k3s v1.37.2+k3s1로 적혀 있어 이 저장소(v1.36.7)와 다릅니다. `require_context`가 kubeletVersion을 v1.36.7+k3s1과 비교하므로 v1.37.2 VM에서는 중단됩니다. 이 주차에서는 공용 파일을 고치지 않았고 결정은 사용자에게 남깁니다.

## 1. 환경 A: cilium-lab (k3s 단일 노드)

`cilium-lab` VM의 `/mnt/study-labs/Cilium`에서 순서대로 실행합니다. 모든 스크립트는 `common/lib.sh`의 `record`와 `require_context`를 쓰고, Pod 대상은 `default` 네임스페이스입니다.

```bash
cd /mnt/study-labs/Cilium
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
cilium status --wait
```

| LAB ID | 스크립트 | 쓰기 | 선행 | 본문 절 | 결과 이미지 |
| --- | --- | --- | --- | --- | --- |
| LAB-05-E1 | `bash week05/e1-pods.sh` | Pod 2개 | 기본 VM, 이미지 다운로드 | 5.1, 5.11.1 | 1/10 (E2와 함께) |
| LAB-05-E2 | `bash week05/e2-veth.sh` | 없음 | E1 | 5.1, 5.11.1 | 1/10 |
| LAB-05-E3 | `bash week05/e3-route.sh` | 없음 | E1 | 5.3.1, 5.7.3, 5.11.1 | 2/10 |
| LAB-05-E4 | `bash week05/e4-mode.sh` | 없음 | Cilium 설치 | 5.8, 5.11.1 | 3/10 |
| LAB-05-E5 | `bash week05/e5-attach.sh` | 없음 | E1(lxc 장치) | 5.3, 5.11.1 | 4/10 |
| LAB-05-E6 | `bash week05/e6-ping-ttl.sh` | ping 트래픽, tcpdump(30초 제한) | E1, 터널 모드, VM의 `sudo`와 `tcpdump` | 5.4, 5.11.1 | 5/10 |
| LAB-05-E8 | `bash week05/e8-monitor.sh` | ping 트래픽, monitor(20초 제한) | E1 | 5.10, 5.11.1 | 6/10 |
| LAB-05-E1 정리 | `bash week05/cleanup.sh` | pod-a, pod-b 삭제 | E1~E8 뒤 | 5.11.1 끝 | 없음 |

실행 순서는 E1 → E2 → E3 → E4 → E5 → E6 → E8 → cleanup입니다. E7과 E9는 환경 B에서 하므로 환경 A의 Pod를 먼저 정리한 뒤 VM을 바꿉니다. 정리는 이 실습의 소유 표시(`cilium-w05`)가 있는 Pod만 지우고 두 이름이 조회되지 않는지 확인합니다. E1이 도중에 실패했을 때도 같은 정리 명령을 씁니다. E2는 Running 확인을 스크립트에서 합니다. E3~E8은 두 Pod의 소유 표시와 Running을 먼저 확인하고 아니면 멈춥니다.

각 명령 아래의 `# 예상(미실행):` 주석은 v1.20.5 소스와 문서에서 끌어낸 예상 출력입니다. `<...>`는 환경마다 다른 값이고, 실행한 뒤 실제 출력으로 바꿉니다.

스크립트마다 `step` 제목, `OBSERVED`(그 실행의 출력), `EXPECTED`(예상, 결과 아님), `판정` 줄을 냅니다. `판정`은 그 줄들의 비교일 뿐 원인을 확정하지 않으며 값이 다르면 실제 값을 기록합니다.

본문은 스크립트 호출만 싣습니다. 스크립트의 동작 가운데 알아 둘 점은 다음과 같습니다.

- E6: tcpdump가 `listening on`을 낼 때까지 최대 15초 기다리고, 응답 TTL과 `cilium_vxlan` 패킷 카운터 전후를 비교하는 줄을 더합니다.
- E8: 기본값 `monitorAggregation: medium`에서는 `<- endpoint` 같은 받은 쪽 이벤트가 나오지 않습니다(`bpf/lib/trace.h` v1.20.5 L181-191). 그래서 요청과 응답이 각각 전달된 `-> endpoint` 줄을 봅니다(2026-12-26 정정). `mktemp` 디렉터리를 쓰고 끝에서 지웁니다. 두 endpoint ID가 붙은 줄이 있는지 판정 줄을 더합니다.
- E5: 에이전트 컨테이너에서 `bpftool`이 실패하면 VM 셸의 `sudo -n bpftool net show`로 돌아갑니다.

## 2. 환경 B: cilium-book (kind 3노드, week05/extra)

원격 PodCIDR 경로, ipcache의 터널 항목, 다른 노드의 health 행은 노드가 둘 이상이어야 보입니다. 같은 ping을 세 자리에서 잡는 E10(VXLAN)과 E11(네이티브)도 환경 B에서 합니다.

```bash
# cilium-book VM 안, 작업 디렉터리는 Cilium/
bash common/kind/up.sh week05/extra
bash week05/extra/e7-ipcache.sh
bash week05/extra/e9-health.sh
bash week05/extra/pods-remote.sh
bash week05/extra/e10-vxlan.sh
bash common/kind/down.sh

# 네이티브 라우팅으로 다시 만들기
bash common/kind/up.sh week05/extra kind.yaml values-native.yaml
bash week05/extra/pods-remote.sh
bash week05/extra/e11-native.sh
bash common/kind/down.sh
```

| LAB ID | 스크립트 | 쓰기 | 결과 이미지 |
| --- | --- | --- | --- |
| LAB-05-E7 | `bash week05/extra/e7-ipcache.sh` | 없음(kind 클러스터 생성은 `up.sh`) | 7/10 |
| LAB-05-E9 | `bash week05/extra/e9-health.sh` | 없음 | 8/10 |
| E10, E11 준비 | `bash week05/extra/pods-remote.sh` | pod-a(kind-worker), pod-c(kind-worker2) | 없음 |
| LAB-05-E10 | `bash week05/extra/e10-vxlan.sh` | ping 트래픽, 세 자리 캡처 | 9/10 |
| LAB-05-E11 | `bash week05/extra/e11-native.sh`(네이티브 클러스터) | ping 트래픽, 세 자리 캡처 | 10/10 |
| kind 정리 | `bash common/kind/down.sh` | kind 클러스터 `kind` 삭제 | 없음 |

주의: 옛 `TOD`와 실습 가이드는 E7과 E9를 단일 노드로 정의했습니다. 현재 구현과 본문은 3노드 kind라 두 ID의 정의가 바뀌었습니다.

### 두 환경의 차이

| 항목 | 환경 A (`week05/`) | 환경 B (`week05/extra/`) |
| --- | --- | --- |
| VM, 클러스터 | `cilium-lab`, k3s 1노드(v1.36.7+k3s1) | `cilium-book`, kind 3노드(Kubernetes v1.33.4) |
| 호스트 네임스페이스 접근 | VM 셸에서 `ip`, `sudo tcpdump` | `docker exec kind-worker`, 캡처는 `nsenter`(`extra/lib.sh`의 `onnode`, `in_node_netns`) |
| 가드 | `common/lib.sh`의 `require_context`(호스트 이름, 노드 1대, k3s 버전) | `common/kind/lib.sh`의 `require_context`(context `kind-kind`) |
| Pod 만들기 | `e1-pods.sh`(소유 표시 `cilium-w05`, 이미지 고정) | `kubectl apply -f extra/manifests/pods.yaml`(`nodeName: kind-worker`, 라벨 `lab: cilium-w05`) |
| 대기 방식 | 캡처 `listening on`, monitor 시작 줄 또는 5초 | `wait_line` |
| 설정 맵 grep 키 | `monitor-aggregation` 포함 | 없음 |
| bpftool | 에이전트, 안 되면 `sudo bpftool` | 에이전트만 |

kind 변형 `extra/e3-route.sh`, `e4-mode.sh`, `e5-attach.sh`, `e6-ping.sh`, `e8-monitor.sh`는 본문이 호출하지 않는 보존 코드입니다. 쓰려면 `kubectl apply -f week05/extra/manifests/pods.yaml` 뒤 `kind-worker`의 Pod가 Ready인지 먼저 확인합니다. 환경 A의 결과와 환경 B의 결과를 같은 표에 섞지 않습니다(Kubernetes 버전, 노드 수, 호스트 접근 방식이 다릅니다).

## 3. 블로그 결과 이미지 자리

`BLOG.md`의 `결과 IMG k/10` 주석 자리에 사용자가 실행 화면을 넣습니다. 파일 이름은 `assets/results/w05-r01.png`~`w05-r10.png`입니다. 값은 모두 예상이며 미검증입니다.

| 자리 | 스크립트 | 화면 |
| --- | --- | --- |
| 1/10 | `week05/e1-pods.sh`, `week05/e2-veth.sh` | Pod 두 개와 pod-a의 ifindex, 짝이 되는 `lxc*` 이름 |
| 2/10 | `week05/e3-route.sh` | pod-a의 `ip route`, `eth0`, 호스트의 `cilium_host`, `cilium_net` |
| 3/10 | `week05/e4-mode.sh` | Routing, Attach Mode, Masquerading, 설정 맵 키, 커널 |
| 4/10 | `week05/e5-attach.sh` | `bpftool net show` |
| 5/10 | `week05/e6-ping-ttl.sh` | ping 전후 `cilium_vxlan` 카운터, `lxc` 캡처, 응답 TTL |
| 6/10 | `week05/e8-monitor.sh` | endpoint ID와 monitor의 endpoint 줄 |
| 7/10 | `week05/extra/e7-ipcache.sh` | kind-worker의 경로와 `hastunnel` 행, 노드별 PodCIDR |
| 8/10 | `week05/extra/e9-health.sh` | `cilium-health status --verbose` |
| 9/10 | `week05/extra/e10-vxlan.sh` | 세 자리의 요청 TTL, 바깥과 안쪽 프레임 길이, 경로 MTU 경계의 ping |
| 10/10 | `week05/extra/e11-native.sh` | pod-c 경로의 다음 홉, `eth0`의 Pod IP, 세 자리의 요청 TTL |

## 4. 정리 순서

1. 환경 A: `bash week05/cleanup.sh`로 pod-a, pod-b를 지웁니다.
2. 환경 B: `bash common/kind/down.sh`로 kind 클러스터를 지웁니다(클러스터 `kind` 한 개, 그 안의 Cilium 설치).
3. VM은 남깁니다. `cilium-book`을 더 쓰지 않으면 Mac에서 `limactl stop cilium-book`, 다음 글을 시작할 때 `limactl start cilium-lab`.
