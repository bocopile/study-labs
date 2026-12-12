# 14주차: WireGuard 투명 암호화 (책 14장)

kind 3노드(native routing, kube-proxy 대체)에 암호화를 끈 채 Cilium 1.20.5를 설치하고, 켜기 전후의 노드 사이 패킷을 캡처한다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week14
week14/e1-before.sh
week14/e2-enable.sh
week14/e3-inspect.sh
week14/cleanup.sh      # e4 는 끈 상태에서 시작한다
week14/e4-capture.sh
week14/cleanup.sh
common/kind/down.sh
```

캡처는 kind Docker 브리지에서 한다. 세 단계(`before`, `after`, `hostnet`)가 같은 필터(`tcp port 80 or udp port 51871`)를 쓰고, pcap은 VM의 증적 경로 아래 `w14-pcap-*/`에 셋 다 남는다. 토큰은 시험용 문자열 `MYSECRETTOKEN`이다. WireGuard 키는 에이전트가 실행할 때 만들며 저장소에 없다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 환경 | 블로그 E1~E3은 k3s 단일 노드(vxlan), 여기는 kind 3노드(native). `Peers` 예상을 0에서 2로 바꿨다 |
| 터널 모드 | 책처럼 native만 만든다. 터널 모드의 이중 캡슐화는 확인하지 않는다 |
| 설치 | 책은 켠 채 설치한 뒤 끈다. 여기는 끈 채 설치한다 |
| IPAM | 책 values에는 `ipam.mode`가 없어 cluster-pool(10.0.0.0/8)이 되고 `ipv4NativeRoutingCIDR` 10.244.0.0/16과 어긋난다. `kubernetes`로 고정했다 |
| 버전 | 책 스크립트는 1.18.4, 여기는 1.20.5 |
| 브리지 이름 | 책의 `docker network list` JSON의 `network_interface`는 Docker에 없는 필드로 보인다(책 출력의 `docker1`, 10.89 대역). `br-<네트워크 ID 12자>`로 만든다 |
| 재시작 | 책 본문의 `helm rollout restart`는 없는 명령이다. `kubectl rollout restart`를 쓴다 |
| testbed | 책의 Deployment, anti-affinity, NodePort Service, nginx-unprivileged 대신 블로그처럼 `nodeName` Pod와 nginx(80) |
| 캡처 | 블로그는 노드 셸 두 개의 tcpdump, 여기는 브리지의 pcap 한 벌 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E4, cleanup | NOT RUN |

정적 검사만 했다. 예상값은 블로그, 책, 문서, 소스 서술에서 가져온 것이고 실행 결과가 아니다.
