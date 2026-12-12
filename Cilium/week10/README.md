# 10주차: L2 Announcements 와 BGP (책 10장)

kind 3노드(kube-proxy 없음). L2(E1~E6)와 BGP(E7~E9)는 따로 한다. 클라이언트와 FRR 는 kind 도커 네트워크의 컨테이너다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week10
week10/e1-precheck.sh
week10/e2-l2-enable.sh
week10/e3-before-announce.sh
week10/e4-l2policy.sh
week10/e5-lease.sh
week10/e6-client.sh
week10/cleanup.sh          # L2 를 지운다. 또는 common/kind/down.sh 후 다시 up
week10/e7-bgp.sh
week10/e8-bgp-peers.sh
week10/e9-label.sh
week10/cleanup.sh
common/kind/down.sh
```

주소 배정(EXTERNAL-IP)과 요청 성공은 E3, E6, E8 에서 따로 확인한다. L2 풀은 `x.y.255.200/29`(`POOL_CIDR` 로 변경), BGP 풀은 서브넷 밖 `192.168.200.0/29`(`BGP_POOL_CIDR`).

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그는 k3s 단일 노드, 여기는 kind 3노드 |
| E3 | 광고 전 클라이언트 요청을 여기서 한다(블로그는 E6 을 둘로 나눠 실행) |
| E4 | 책의 nodeSelector(control-plane 제외)와 `^eth0` 을 그대로 쓴다(블로그는 뺌) |
| E5 | 에이전트 상태와 로그는 Lease holder 노드에서 읽는다 |
| E6, E7 | 블로그가 미확인으로 둔 같은 L2 클라이언트와 FRR 위치를 kind 네트워크 컨테이너로 정했다 |
| E7 | BGP 노드는 책처럼 worker 만(블로그는 모든 linux 노드). localPort 없음. 타이머와 Graceful Restart, community, localPreference 는 책 값 |
| E9 | 20초 한 번 대신 FRR 경로가 빠지는지 60초까지 본다 |
| 풀 | L2 와 BGP 풀을 `announcement` 라벨로 나눴다 |
| 버전 | FRR 10.3.1(책 템플릿과 같음) |

## 이미지

httpd:2.4, nicolaka/netshoot:v0.14, quay.io/frrouting/frr:10.3.1 (digest 고정, linux/arm64 있음).

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E9, cleanup | NOT RUN |

정적 검사만 했다. 예상값은 블로그와 책에서 가져온 것이고 실행 결과가 아니다.
