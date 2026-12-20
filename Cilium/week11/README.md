# 11주차: masquerading, Egress Gateway, Bandwidth Manager (책 11장)

kind 5노드(control-plane 1, 일반 워커 2, egress 워커 2)에 Cilium 1.20.5를 설치한다. 클러스터 밖 서버는 kind Docker 네트워크에 붙인 `kicbase/echo-server:1.0`(arm64 지원)이고, 서버 로그에 찍힌 출발지 IP로 판정한다. 본문은 블로그의 11주차(Cilium Up & Running 11장)다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN이다. 예상은 블로그, 책, 소스 서술에서 가져온 것이고 실행 결과가 아니다.

## 환경

| 항목 | 값 |
| --- | --- |
| 환경 분류 | B(다중 노드, kind 5노드)와 D(외부 통신: 클러스터 밖 echo 컨테이너, 이미지 내려받기, 노드 컨테이너의 보조 IP). 클러스터 밖이란 같은 kind Docker 네트워크의 컨테이너이며 VM 밖 인터넷 서버가 아니다 |
| VM | `cilium-book`(Lima, Docker, kind). 만드는 방법은 7주차 1편. `cilium-lab`(3~6주차)과 동시에 켜면 메모리가 부족할 수 있다(VM 정의는 8 vCPU, 24GiB) |
| Kubernetes | kindest/node v1.33.4(digest 고정, `week11/kind.yaml`). 책 p236의 노드는 v1.33.1이다(SOURCES 기록, 패치 버전만 다르다) |
| Cilium | 1.20.5(`common/kind/env.sh`), VXLAN 터널, `kubeProxyReplacement: true`, masquerade는 기본(iptables) |
| 클러스터 이름 | `kind` 고정이다. 7, 8, 10주차 등 다른 주차의 kind 클러스터가 있으면 `common/kind/up.sh`가 멈추므로 먼저 `common/kind/down.sh`로 지운다 |
| 외부 접속 | echo 서버, netshoot 이미지를 레지스트리에서 받는다. 오프라인에서는 실행할 수 없다 |
| 노드 변경 | e6은 egress 노드 컨테이너(`kind-worker3`, `kind-worker4`)에 보조 IP를 `ip addr add`로 더한다. 중단되면 `cleanup.sh`가 되돌린다 |

## LAB ID와 스크립트

실행 위치는 `cilium-book` VM 안의 `Cilium/`이다(`limactl shell cilium-book`). 블로그의 순서가 이 표의 순서다.

| ID | 스크립트 | 성격 | 선행 | 끝의 복구 |
| --- | --- | --- | --- | --- |
| (준비) | `bash common/kind/up.sh week11` | 쓰기: kind 클러스터와 Cilium 설치 | 같은 이름의 kind 클러스터 없음 | `common/kind/down.sh` |
| LAB-11-E4 | `bash week11/e4-source-ip.sh` | 쓰기: echo 컨테이너 `cilium-echo`, Pod `client` | 준비 | `cleanup.sh` |
| LAB-11-E1 | `bash week11/e1-masq-status.sh` | 읽기 전용 | 준비 | 없음 |
| LAB-11-E2 | `bash week11/e2-nonmasq-list.sh` | 쓰기: Helm 값, 에이전트 재시작 | 준비, ip-masq-agent ConfigMap 없음 | Helm 값을 되돌린다(에이전트는 재시작하지 않는다) |
| LAB-11-E5 | `bash week11/e5-nonmasq-hang.sh` | 쓰기: Helm 값, `client` 재생성, 캡처 컨테이너 | E4(`cilium-echo`) | Helm 값, 캡처 컨테이너, `client`를 되돌리고 지운다(에이전트는 재시작하지 않는다) |
| LAB-11-E6 | `bash week11/e6-egress-gateway.sh` | 쓰기: Egress Gateway, 노드 라벨, 보조 IP, 정책, 테넌트 Pod | 준비 | 되돌리지 않는다. `cleanup.sh` |
| LAB-11-E3 | `bash week11/e3-field-name.sh` | 읽기 전용 | E6(CRD가 있어야 한다) | 없음 |
| LAB-11-E7 | `bash week11/e7-outside-cidr.sh` | 쓰기: 두 번째 echo 컨테이너 `cilium-echo2`, Pod `client` | E6(정책과 `hr-client`가 살아 있어야 한다) | `cleanup.sh` |
| LAB-11-E8 | `bash week11/e8-bandwidth.sh` | 쓰기: Helm 값, Pod 2개 | 준비 | Helm 값과 Pod를 되돌린다(에이전트는 재시작하지 않는다). kind에서는 BLOCKED(exit 3)가 기대값이다 |
| LAB-11 정리 | `bash week11/cleanup.sh` | 삭제 | 마지막에 한다 | - |
| LAB-11 kind 정리 | `bash common/kind/down.sh` | 삭제: 클러스터 | cleanup 뒤 | - |

```bash
# cilium-book VM 안, Cilium/ 에서
bash common/kind/up.sh week11
bash week11/e4-source-ip.sh
bash week11/e1-masq-status.sh
bash week11/e2-nonmasq-list.sh
kubectl -n kube-system rollout restart ds/cilium deployment/cilium-operator   # e2 가 되돌린 값을 반영한다(블로그 본문과 같다)
bash week11/e5-nonmasq-hang.sh
bash week11/e6-egress-gateway.sh
bash week11/e3-field-name.sh      # CRD 가 생긴 뒤에 한다
bash week11/e7-outside-cidr.sh
bash week11/e8-bandwidth.sh
bash week11/cleanup.sh
bash common/kind/down.sh
```

- 이 순서는 블로그 본문의 순서와 같다(E4, E1, E2, E5, E6, E3, E7, E8). 이전 판 README는 E4를 E2 뒤에 두었다. E2가 Helm 값만 되돌리고 에이전트를 재시작하지 않으므로, 재시작 없이 E4를 하면 eBPF masquerade와 ip-masq-agent가 켜진 상태가 남아 E4의 접속이 멈출 수 있다(추정. 근거는 블로그 E5 절과 같은 이유로, 기본 제외 목록에 `172.16.0.0/12`가 있기 때문이다).
- `lab_restore_helm`(`common/settings.sh`)은 Helm 값만 되돌린다. e2, e5, e8의 복구 뒤에는 에이전트가 자동으로 재시작되지 않는다. 다음 실습이 `apply_cilium`으로 켜면서 재시작하므로 이어서 실행할 때는 문제가 없고, 처음 상태를 확인하려면 위처럼 직접 재시작한다.
- E8은 E7과 상관없이 실행할 수 있다.
- `bash`를 붙여 실행한다(다른 주차 README와 같은 표기).

## 가드와 소유 표시

- `week11/guard.sh`의 `require_week11`이 모든 스크립트의 시작에서 `cilium-book` VM, context `kind-kind`, `common/kind/up.sh`가 만든 클러스터인지(생성 때 적어 둔 노드 ID와 같은 노드), 노드 5대의 이름, kubelet v1.33.4, `kind-worker3`와 `kind-worker4`의 `egress-node=true` 라벨, Cilium 차트 1.20.5를 확인한다. 어긋나면 실행을 거부한다. `cleanup.sh`는 일부만 만들어진 상태에서도 정리할 수 있도록 앞의 세 가지(VM, 클러스터 소유, 노드 이름)만 확인한다.
- Kubernetes 객체는 `cilium-week11` 소유 표시(`common/ownership.sh`의 `owned_apply`, `owned_delete`)로 만들고 지운다. 표시 없는 같은 이름의 객체(`client`, `hr`, `sales` 네임스페이스 등)는 덮어쓰거나 지우지 않고 멈춘다. 삭제는 UID와 resourceVersion을 조건으로 건다.
- Docker 컨테이너(`cilium-echo`, `cilium-echo2`, `cilium-echo-dump`)는 라벨 `cilium-lab=week11`과 생성 직후 상태 파일에 적어 둔 컨테이너 ID가 모두 맞을 때만 지운다. 같은 이름의 다른 컨테이너가 있으면 멈추고 지우지 않는다.
- 보조 IP는 추가에 성공한 주소와 노드 컨테이너 ID만 상태 파일에 남기고, 복구는 그 노드 ID가 같을 때만 한다. 노드 라벨과 Helm 값도 `common/settings.sh`의 변경 전 값 기록으로 되돌린다.
- 상태 파일은 `$HOME/.local/state/cilium-lab/<kube-system UID>/cilium-week11/`에 있다. 증적은 `common/evidence.sh`의 `record`가 남긴다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 환경 | 책은 AKS와 kind 예제, 여기는 `cilium-book`의 kind 5노드와 컨테이너 서버. Pod 대역은 10.244 |
| 외부 서버 | 책은 echo-server를 `--platform=linux/amd64`로 띄운다. 1.0 태그는 arm64 manifest가 있어 에뮬레이션 없이 digest로 고정했다 |
| E3 순서 | Egress Gateway를 켠 뒤에 한다(꺼진 설치에 CRD가 있는지 확인하지 못했다) |
| kind.yaml | 책은 워커에 `InitConfiguration` 패치를 쓴다. 워커는 join 설정을 쓰므로 `JoinConfiguration`으로 바꿨다. 적용 여부(egress 워커의 라벨과 taint)는 E1이 보여 준다 |
| E6 | 책의 hr에 sales 테넌트를 더했다. egress IP는 kind 대역의 `.0.100`, `.0.101`을 실행 때 계산한다. 정책 목적지는 책의 `/16`이 아니라 서버 `/32` |
| 책의 `excludeCIDRs` | 실제 CRD 필드는 `excludedCIDRs`(E3) |
| E8 | `cilium/netperf`(amd64 전용) 대신 netshoot의 `iperf3`. 책은 kind에서 동작하지 않는다고 쓰고 AKS를 쓴다. 켜지지 않으면 BLOCKED(exit 3). AKS 절차는 옮기지 않았다 |
| 책의 ip-masq-agent ConfigMap | 책의 ConfigMap 적용 단계는 스크립트로 옮기지 않았다(E2는 ConfigMap 없는 기본 목록을 본다) |

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1(w11-r01) | `week11/e4-source-ip.sh` | 200, 종료 코드, 서버 로그의 출발지 |
| 2(w11-r02) | `week11/e1-masq-status.sh` | Masquerading, KubeProxyReplacement, 커널, 노드 표 |
| 3(w11-r03) | `week11/e2-nonmasq-list.sh` | ipmasq 목록과 재시작 뒤 Masquerading 줄 |
| 4(w11-r04) | `week11/e5-nonmasq-hang.sh` | 포함 CIDR, 접속 결과, 서버 캡처 |
| 5(w11-r05) | `week11/e6-egress-gateway.sh` | 접속 결과와 서버 로그 |
| 6(w11-r06) | `week11/e3-field-name.sh` | explain 출력 |
| 7(w11-r07) | `week11/e6-egress-gateway.sh` | 두 노드의 `bpf egress list`와 nat-stats |
| 8(w11-r08) | `week11/e7-outside-cidr.sh` | 접속 결과와 두 번째 서버 로그 |
| 9(w11-r09) | `week11/e8-bandwidth.sh` | BandwidthManager 줄, BLOCKED 또는 iperf3 두 번 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E7, 정리 | NOT RUN |
| E8 | NOT RUN (kind에서는 BLOCKED 가능성이 높다. 책 p238) |

정적 검사만 했다: `bash -n` 11개 파일, YAML 7개 파싱, 가드의 `jq` 식을 합성 입력으로 시험(클러스터에는 접근하지 않았다). 클러스터와 Docker에 쓰는 명령은 실행하지 않았다.
