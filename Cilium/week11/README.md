# 11주차: masquerading, Egress Gateway, Bandwidth Manager (책 11장)

kind 5노드(control-plane, 워커 2, egress 워커 2)에 Cilium 1.20.5를 설치한다. 클러스터 밖 서버는 kind Docker 네트워크에 붙인 `kicbase/echo-server:1.0`(arm64 지원)이고, 서버 로그에 찍힌 출발지 IP로 판정한다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week11
week11/e1-masq-status.sh
week11/e2-nonmasq-list.sh
week11/e4-source-ip.sh
week11/e5-nonmasq-hang.sh
week11/e6-egress-gateway.sh
week11/e3-field-name.sh      # CRD 가 생긴 뒤에 한다
week11/e7-outside-cidr.sh
week11/e8-bandwidth.sh
week11/cleanup.sh
common/kind/down.sh
```

e8은 e7과 상관없이 돌 수 있다. e2, e5, e8은 끝에 설정을 되돌리고, e6과 e7의 것은 `cleanup.sh`가 되돌린다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 환경 | 블로그는 k3s 단일 노드에 서버 VM과 두 번째 노드, 여기는 kind 5노드와 컨테이너 서버. Pod 대역은 10.42가 아니라 10.244 |
| 외부 서버 | 블로그는 `python3 -m http.server`, 책은 echo-server를 `--platform=linux/amd64`로 띄운다. 1.0 태그는 arm64 manifest가 있어 에뮬레이션 없이 digest로 고정했다 |
| E3 순서 | 블로그는 E1 다음이지만 여기서는 Egress Gateway를 켠 뒤에 한다(꺼진 설치에 CRD가 있는지 확인하지 못했다) |
| kind.yaml | 책은 워커에 `InitConfiguration` 패치를 쓴다. 워커는 join 설정을 쓰므로 `JoinConfiguration`으로 바꿨다(적용 여부는 e1에서 확인) |
| E6 | 블로그의 hr에 책의 sales 테넌트를 더했다. egress IP는 kind 대역의 `.0.100`, `.0.101`을 실행 때 계산한다. 정책 목적지는 책의 `/16`이 아니라 서버 `/32` |
| 책의 `excludeCIDRs` | 실제 필드는 `excludedCIDRs`(E3) |
| E8 | `cilium/netperf`(amd64 전용) 대신 netshoot의 `iperf3`. 책은 kind에서 동작하지 않는다고 쓰고 AKS를 쓴다. 켜지지 않으면 BLOCKED(exit 3). AKS 절차는 옮기지 않았다 |
| 책의 ip-masq-agent ConfigMap | 블로그 E2에 없어 넣지 않았다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E7, cleanup | NOT RUN |
| E8 | NOT RUN (kind에서는 BLOCKED 가능성이 높다. 책 p238) |

정적 검사만 했다. 예상값은 블로그, 책, 소스 서술에서 가져온 것이고 실행 결과가 아니다.
