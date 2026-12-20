# 8주차: 성능 기능 (책 8장)

환경 B: `cilium-book` VM의 kind 5노드(control-plane 1, worker 4, 영역 zone-a 2대와 zone-b 2대, kube-proxy 없음), native routing, BPF 마스커레이딩, Cilium 1.20.5, kind 노드 Kubernetes v1.33.4. 블로그 본문의 실습은 `LAB-08-E1`~`E4`와 `LAB-08-X1`~`X4`로 부른다. 각 스크립트는 바꾼 Helm 값과 만든 리소스를 끝에서 되돌린다.

## LAB ID와 스크립트

| LAB ID | 스크립트 | 성격 | 블로그의 절 | 환경 |
| --- | --- | --- | --- | --- |
| LAB-08-E1 | `e1-baseline.sh` | 읽기 | 실습 클러스터와 시작 값 | B |
| LAB-08-X1 | `x1-traffic-distribution.sh` | 쓰기(원복) | Service Traffic Distribution | B |
| LAB-08-E2 | `e2-lrp.sh` | 쓰기(원복) | Local Redirect Policy | B |
| LAB-08-X2 | `x2-dsr.sh` | 쓰기(원복) | DSR | B, 클라이언트 컨테이너 |
| LAB-08-E3 | `e3-xdp.sh` | 쓰기(원복) | XDP | B |
| LAB-08-E4 | `e4-maglev.sh` | 쓰기(원복) | Maglev 상태 줄 | B |
| LAB-08-X3 | `x3-maglev-bgp.sh` | 쓰기(원복), FRR 컨테이너 | Maglev, 두 입구 노드 | B와 D |
| LAB-08-X4 | `x4-netkit.sh` | 새 클러스터, Pod 생성 | netkit | B(새 클러스터) |
| (정리) | `cleanup.sh` | 삭제, 원복 | 실습 정리 | B |

E는 블로그가 책의 시연을 줄여 만든 실습이고 X는 책의 시연을 이 환경에 맞게 바꾼 실습이다. 블로그 본문은 두 종류를 모두 쓴다. 번호와 파일 이름은 `x1`처럼 소문자를 유지한다.

## 실행 순서

블로그의 절 순서와 같다. 이전 주차의 kind 클러스터가 남아 있으면 먼저 `common/kind/down.sh`로 지운다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week08
week08/e1-baseline.sh
week08/x1-traffic-distribution.sh
week08/e2-lrp.sh
week08/x2-dsr.sh
week08/e3-xdp.sh
week08/e4-maglev.sh
week08/x3-maglev-bgp.sh      # FRR 컨테이너를 kind 네트워크에 띄운다. x1 이 만든 echo 를 지운 상태에서
week08/cleanup.sh            # 중간에 끊겼을 때도 실행
common/kind/down.sh
common/kind/up.sh week08 kind.yaml values-netkit.yaml
week08/x4-netkit.sh
common/kind/down.sh
```

커널 지원이 없으면 스크립트가 `BLOCKED:`를 내고 종료 코드 3으로 끝난다. 기능이 켜졌다는 출력은 성능 개선의 증거가 아니며 처리량과 지연은 재지 않는다.

## 가드와 정리 규칙

- `guard.sh`의 `require_env_b`가 모든 스크립트의 시작에서 검사한다. kind 컨텍스트, 노드 다섯 대의 이름과 arm64, kubelet 버전, 영역 라벨, Cilium 차트 버전, `routing-mode=native`, KPR, BPF 마스커레이딩을 확인한다. netkit 스크립트는 `datapath-mode=netkit`을, 나머지는 netkit이 아님을 요구한다. 이전 실행의 복구 기록이 남아 있으면 `cleanup.sh`를 먼저 하라며 멈춘다. 설정 키 이름은 `cilium-config`를 읽는다는 가정이며 확인하지 않았다.
- 리소스는 `study-labs.dev/owner` 소유 표시와 UID 조건이 맞을 때만 지운다(`owned_delete`). 이미 있는 같은 이름의 객체는 덮어쓰지 않는다.
- 컨테이너(`w8-frr`, `w8-client`)는 `lab=cilium-w08` 라벨과 만들 때 상태 경로에 적어 둔 전체 ID가 모두 맞을 때만 지운다. 이름만 같은 다른 컨테이너가 있으면 지우지 않고 멈춘다.
- Helm 값은 `set_values`가 변경 전 값을 기록하고, 원복은 `restore_values`가 기록이 있을 때만 하며 원복 뒤 Operator와 Agent를 재시작해 반영한다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그가 이전 판에서 쓰던 k3s 단일 노드가 아니라 kind 5노드(native, BPF masquerade)다. 3주차 `cilium-lab`(VXLAN, iptables 마스커레이딩)과 값이 다르다 |
| E1 | VM NIC 드라이버 대신 kind 노드의 veth 를 본다 |
| E2 | 에이전트마다 service list 가 다르므로 백엔드 노드와 다른 노드를 함께 본다. 클라이언트 요청을 추가했다 |
| E3 | veth 는 XDP 를 지원하므로 책의 "드라이버에 따라 무시" 경로가 안 나올 수 있다 |
| X2 | amd64 전용 `quay.io/isovalent-dev/egressgw-whatismyip` 대신 `traefik/whoami`. 백엔드 1개 고정 |
| X3 | 책의 고정 포트 반복 대신 같은 포트를 두 BGP 노드에 각각 보낸다(정적 /32 경로). FRR은 이 저장소가 쓰는 10.3.1이고 책의 FRR 버전(v8.2.2로 적어 둔 것)은 책 원본으로 다시 확인하지 못했다. 로컬 ASN 64512, Cilium 64513의 eBGP이며 10주차의 iBGP(64512 양쪽) 템플릿과 같지 않다 |
| X1 | curl 루프 Deployment 대신 영역별 클라이언트 1개, 100회 |
| 만들지 않은 것 | node-local DNS LRP 예제(책 p152~p155), `dsr-xdp.sh`(Cilium 저장소 최신 복제, 1.17.5, amd64 echoserver), native XDP |

## 이미지

| 이미지 | linux/arm64 |
| --- | --- |
| nginx:1.29, traefik/whoami:v1.11.0, kicbase/echo-server:1.0, nicolaka/netshoot:v0.14, quay.io/frrouting/frr:10.3.1 (모두 digest 고정) | 있음(이전 확인 기록 기준, 이번에 레지스트리에서 다시 확인하지 않았다) |
| quay.io/isovalent-dev/egressgw-whatismyip:latest (쓰지 않음) | 없음(amd64) |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E4, X1~X4, cleanup, guard | NOT RUN. `bash -n`만 통과 |

VM 커널의 `CONFIG_NETKIT`, XDP, 5노드의 메모리 사용량, DSR 반환 경로, 가드가 읽는 `cilium-config` 키 이름은 확인하지 않았다. 정적 검사만 했다.
