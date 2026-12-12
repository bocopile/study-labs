# 8주차: 성능 기능 (책 8장)

kind 5노드(control-plane 1, worker 4, 영역 2개, kube-proxy 없음), native routing. E1~E4 는 블로그의 `LAB-08-E1`~`E4`, x1~x4 는 책 시연 중 블로그 실습에 없는 것이다. 각 스크립트는 바꾼 Helm 값과 만든 리소스를 끝에서 되돌린다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week08
week08/e1-baseline.sh
week08/e2-lrp.sh
week08/e3-xdp.sh
week08/e4-maglev.sh
week08/x1-traffic-distribution.sh
week08/x2-dsr.sh
week08/x3-maglev-bgp.sh      # FRR 컨테이너를 kind 네트워크에 띄운다
week08/cleanup.sh            # 중간에 끊겼을 때도 실행
common/kind/down.sh
common/kind/up.sh week08 kind.yaml values-netkit.yaml
week08/x4-netkit.sh
common/kind/down.sh
```

커널 지원이 없으면 스크립트가 `BLOCKED:` 를 내고 종료 코드 3으로 끝난다. 기능이 켜졌다는 출력은 성능 개선의 증거가 아니며 처리량과 지연은 재지 않는다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그는 k3s 단일 노드(vxlan, iptables), 여기는 kind 5노드(native, BPF masquerade). E1 예상값이 다르다 |
| E1 | VM NIC 드라이버 대신 kind 노드의 veth 를 본다 |
| E2 | 에이전트마다 service list 가 다르므로 백엔드 노드와 다른 노드를 함께 본다. 클라이언트 요청을 추가했다 |
| E3 | veth 는 XDP 를 지원하므로 블로그의 "드라이버에 따라 무시" 경로가 안 나올 수 있다 |
| DSR | 블로그는 실습하지 않는다. native routing 인 이 클러스터에서 x2 로 본다 |
| x2 | amd64 전용 `quay.io/isovalent-dev/egressgw-whatismyip` 대신 `traefik/whoami`. 백엔드 1개 고정 |
| x3 | 책의 고정 포트 반복 대신 같은 포트를 두 BGP 노드에 각각 보낸다(정적 /32 경로). FRR 10.3.1(책 v8.2.2) |
| x1 | curl 루프 Deployment 대신 영역별 클라이언트 1개, 100회 |
| 만들지 않은 것 | node-local DNS LRP 예제(책 p152~p155), `dsr-xdp.sh`(Cilium 저장소 최신 복제, 1.17.5, amd64 echoserver), native XDP |

## 이미지

| 이미지 | linux/arm64 |
| --- | --- |
| nginx:1.29, traefik/whoami:v1.11.0, kicbase/echo-server:1.0, nicolaka/netshoot:v0.14, quay.io/frrouting/frr:10.3.1 (모두 digest 고정) | 있음 |
| quay.io/isovalent-dev/egressgw-whatismyip:latest (쓰지 않음) | 없음(amd64) |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E4, x1~x4, cleanup | NOT RUN |

VM 커널의 `CONFIG_NETKIT`, XDP, 5노드의 메모리 사용량, DSR 반환 경로는 확인하지 않았다. 정적 검사만 했다.
