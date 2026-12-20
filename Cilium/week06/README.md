# 6주차: Service Networking (책 6장)

KPR이 Service 주소를 바꾸는 지점을 같은 연결 하나에서 확인하고, 변환 정보를 쓰는 agent가 없을 때를 본다(앞글). 어피니티와 LoadBalancer IP 배정은 뒷글(06B)이다. 본문은 블로그의 6주차 앞글과 뒷글(Cilium Up & Running 6장)이다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN이다. 스크립트가 찍는 EXPECTED는 소스와 문서에서 읽은 예측이고 실행 결과가 아니다.

## 선행 조건

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준). Helm으로 설치한 상태(`common/install-cilium.sh`) |
| Kubernetes | k3s v1.36.7+k3s1, 노드 1대. `common/lib.sh`의 `LAB_K3S_VERSION`과 `vm/cilium-lab.yaml`이 같은 값을 쓴다 |
| VM | E1~E8, 06B-E1은 기본 `cilium-lab`. 설정을 바꾸는 E9, E10, 06B-E2는 일회용 VM `cilium-lab-w06`을 권한다 |
| 호스트 | Apple Silicon Mac, Lima 2.x. VM마다 메모리 8GiB를 쓰므로 한 번에 하나만 켠다 |
| 도구 | VM 안에 `sudo`(암호 없이), `jq`, `helm`, `cilium` CLI. 관찰에는 `tcpdump`, `bpftool`이 있으면 좋고 netshoot 안의 `python3`을 쓴다. 없으면 해당 섹션만 건너뛴다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있다 |

[3주차](../week03/README.md)에서 기본 VM을 만든 상태에서 시작한다. 본문에서 읽은 소스는 Cilium v1.20.5 태그이고 Linux 소스는 v6.12다. 실습 VM의 커널과 같지 않다.

## 1. VM 준비 (Mac, `study-labs` 루트)

E1~E8과 06B-E1은 3주차의 `cilium-lab`을 그대로 쓴다. 꺼져 있으면 `limactl start cilium-lab` 뒤 `limactl shell cilium-lab`로 들어간다.

E9(KPR을 끄고 agent를 다시 시작), E10(노드의 유일한 agent를 0개로), 06B-E2(클러스터 범위 IP 풀 생성)는 **클러스터 전역 상태를 바꾼다.** 복구가 실패하면 VM을 다시 만들어야 하므로 기본 VM 대신 같은 정의의 일회용 VM을 쓴다. 이 VM은 기본 설치(`installCilium=true`)로 만든다.

```bash
limactl list                      # 같은 이름이 있으면 멈추고 무엇인지 확인한다. 스크립트는 VM을 지우지 않는다
limactl stop cilium-lab           # 메모리 때문에 끈다. 이미 꺼져 있으면 건너뛴다
limactl start --name=cilium-lab-w06 --tty=false Cilium/vm/cilium-lab.yaml
limactl shell cilium-lab-w06
```

clone 위치가 `~/IdeaProjects/study-labs`가 아니면 [기본 환경 안내](../common/README.md)의 마운트 옵션을 함께 준다.

가드는 스크립트 안에 있다.

- `week06/guard.sh`의 `require_env_a`가 호스트 이름(`lima-cilium-lab` 또는 `lima-cilium-lab-w06`), kubeconfig, context, 단일 노드와 k3s 버전, Cilium 차트 버전(1.20.5), `kube-proxy-replacement` 값(기본은 true)을 확인한다. 어긋나면 실행을 거부한다.
- E9, E10, 06B-E2는 `require_env_e`가 더해진다. 일회용 VM에서는 그대로 실행하고, 기본 `cilium-lab`에서는 `LAB06_ALLOW_CLUSTER_CHANGE=yes`를 명시해야 한다.
- 객체는 `cilium-w06`(앞글), `cilium-w06b`(뒷글) 소유 표시로 만들고 지운다(`common/ownership.sh`의 `owned_apply`, `owned_delete`). 표시 없는 같은 이름의 객체는 건드리지 않는다. 네임스페이스는 소유 라벨, 소유 표시, 생성 때 적어 둔 UID가 모두 맞을 때만 지운다.
- Helm 값 변경은 `lab_change_helm`, 복구는 `lab_restore_helm`(`common/settings.sh`)을 쓴다. DaemonSet `nodeSelector`는 변경 전 값을 `lab_state_dir`의 파일에 저장하고 복구 뒤 같은 값인지 비교한다.

## 2. 실행 순서 (VM 안)

```bash
cd /mnt/study-labs/Cilium
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
```

| ID | 스크립트 | 환경 | 쓰기 | 선행 |
| --- | --- | --- | --- | --- |
| LAB-06-E1 | `bash week06/e1-kpr-state.sh` | A | 읽기 전용 | Cilium 설치 |
| LAB-06-E2 | `bash week06/e2-setup.sh` | A | `w6` 네임스페이스와 워크로드 | 이미지 다운로드, 빈 `w6` |
| LAB-06-E3 | `bash week06/e3-maps.sh` | A | 읽기 전용 | E2 |
| LAB-06-E4~E7 | `bash week06/e4-socket.sh` | A | 읽기 전용(연결 하나, 백그라운드 캡처) | E2. 약 40초 걸린다 |
| LAB-06-E9 (선택) | `bash week06/e9-kpr-off.sh` | E | Cilium 설정 변경과 복구 | E2, KPR true. 같은 실행 안에서 E4~E7을 KPR false로 다시 본다 |
| LAB-06-E10 (선택) | `bash week06/e10-agent-down.sh` | E | agent 0개, 백엔드 Pod 삭제, 복구 | E2, KPR true(E9 복구 뒤) |
| LAB-06-E8 | `bash week06/cleanup.sh` | A | `w6` 삭제 | 마지막에 한다 |
| LAB-06B-E1 | `bash week06/part2/e1-affinity.sh` | A | `w6b` 네임스페이스와 워크로드, Service 수정 | 이미지 다운로드, 빈 `w6b` |
| LAB-06B-E2 (선택) | `bash week06/part2/e2-lbipam.sh` | E | 클러스터 범위 `CiliumLoadBalancerIPPool` | 06B-E1, 다른 풀이 없음 |
| 06B 정리 | `bash week06/part2/cleanup.sh` | A | 풀과 `w6b` 삭제 | 마지막에 한다 |

- E4~E7은 본문의 터미널 A(캡처), B(연결), C(읽기), D(monitor)를 스크립트 하나가 나눠 돌린다. 연결은 본문과 같이 30초 연다. 같은 연결 하나를 읽어야 해서 E4, E5, E6, E7을 따로 실행하는 스크립트는 없다.
- 본문의 E11(Service 100개)은 본문에 대응하는 블록이 없어 이 폴더에도 스크립트가 없다.
- E9, E10이 중간에 멈추면 복구를 먼저 한다: `bash week06/e9-kpr-off.sh --restore`, `bash week06/e10-agent-down.sh --restore`. 복구 기록이 남아 있으면 `cleanup.sh`는 멈춘다.
- 이미지는 `httpd:2.4`, `ghcr.io/stefanprodan/podinfo:6.7.1`, `nicolaka/netshoot:v0.14@sha256:...`(5주차 매니페스트와 같은 값)이다. httpd와 podinfo는 digest를 고정하지 못했고 태그가 레지스트리에 있는지 조회하지 않았다. `ImagePullBackOff`가 나면 매니페스트(`manifests/w6.yaml`, `part2/manifests/w6b.yaml`)의 태그를 확인해 고친다.
- 스크립트는 `kubectl exec ds/cilium`에 `-c cilium-agent`를 붙인다(본문 명령에는 없다). 같은 명령이고 "Defaulted container" 안내가 출력에 섞이지 않게 하려는 것이다.

## 3. 정리

```bash
bash week06/part2/cleanup.sh   # 06B를 했다면 먼저
bash week06/cleanup.sh         # E9, E10 복구 기록이 없을 때만 진행한다
```

Cilium 설치와 일회용 VM은 지우지 않는다. 일회용 VM은 Mac에서 `limactl delete -f cilium-lab-w06`으로 지운다. VM 안의 상태와 증적도 함께 없어지므로 필요한 출력은 먼저 옮긴다. 본문의 명령으로 직접 만든 `w6`, `w6b`는 소유 표시가 없어 스크립트가 지우지 않는다. 본문의 명령으로 직접 지운다.

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1(w06-r01) | `week06/e1-kpr-state.sh` | cilium status와 KUBE-SEP 줄 수 |
| 2(w06-r02) | `week06/e1-kpr-state.sh` | KubeProxyReplacement Details와 ConfigMap 키 |
| 3(w06-r03) | `week06/e3-maps.sh` | Pod IP, EndpointSlice, service list, bpf lb list, 대조 판정 |
| 4(w06-r04) | `week06/e4-socket.sh` | 터미널 B의 첫 줄, /proc/net/tcp, Pod IP, E4 판정 근거 |
| 5(w06-r05) | `week06/e4-socket.sh` | bpf socknat list와 bpftool cgroup tree |
| 6(w06-r06) | `week06/e4-socket.sh` | SYN 캡처 중 출발 주소와 포트가 같은 줄 |
| 7(w06-r07, 선택) | `week06/e4-socket.sh` | trace-sock 이벤트(없을 수도 있다) |
| 8(w06-r08) | `week06/e9-kpr-off.sh` | KPR false에서 /proc/net/tcp, getpeername, SYN, cil_sock 수 |
| 9(w06-r09) | `week06/e10-agent-down.sh` | agent 0개에서 요청 10번, 백엔드 삭제 뒤 30번 |
| 10(w06-r10) | `week06/e10-agent-down.sh` | 복구 뒤 service list, 요청 20번, restored |
| 뒷글 1(w06-r21) | `week06/part2/e1-affinity.sh` | 어피니티 전후의 hostname 집계 |
| 뒷글 2(w06-r22) | `week06/part2/e2-lbipam.sh` | 풀 생성 전후의 EXTERNAL-IP와 service list |

## 검증 상태

| 항목 | 상태 | 비고 |
| --- | --- | --- |
| E1 `e1-kpr-state.sh`, E2 `e2-setup.sh`, E3 `e3-maps.sh` | NOT RUN | |
| E4~E7 `e4-socket.sh` | NOT RUN | `tcpdump` 출력 형식, `socknat list`의 쿠키 표기, `trace-sock` 시작 줄은 확인하지 못했다. 스크립트는 형식을 가정한 판정을 하지 않고 줄을 그대로 보인다 |
| E9 `e9-kpr-off.sh` | NOT RUN | 이 VM(`--disable-kube-proxy`)에서 KPR을 끄면 Service DNS가 유지되는지는 확인하지 못했다. 복구 경로는 정적 읽기만 했다 |
| E10 `e10-agent-down.sh` | NOT RUN | 복구(`nodeSelector` 원복)는 정적 읽기만 했다 |
| E8 `cleanup.sh` | NOT RUN | |
| 06B `e1-affinity.sh`, `e2-lbipam.sh`, `cleanup.sh` | NOT RUN | 문서용 대역 192.0.2.0/24는 밖에서 닿는지 시험하지 않는다 |
| 가드의 거부 동작(다른 VM, 기본 VM의 E 실험) | NOT RUN | VM이 필요하다 |
| `bash -n` (스크립트 12개(`guard.sh`, `lib-week.sh` 포함)) | STATIC ONLY | 2026-12-19 통과 |
| `shellcheck` | NOT RUN | 개발 Mac에 설치돼 있지 않았다 |
| 매니페스트 3개 YAML 파싱(`ruby` `YAML.load_stream`) | STATIC ONLY | 2026-12-19 통과. 스키마와 CRD 적용 검사는 하지 않았다 |
| `hex_to_ip`, 출력 파싱(`sed`, `awk`) | STATIC ONLY | Mac에서 직접 만든 샘플 문자열로만 확인했다. 실제 출력과의 일치는 미확인 |

`[예상 - 미검증]`과 `EXPECTED`는 실행 결과가 아니다.
