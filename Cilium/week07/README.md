# 7주차: Ingress 와 Gateway API (책 7장)

kind 3노드(control-plane 1, worker 2, kube-proxy 없음)에서 Ingress 가 만드는 객체, 주소 배정과 L2 응답, Gateway API 를 확인한다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week07
week07/e1-ingress.sh          # 앞 글
week07/e2-objects.sh
week07/e3-pool.sh             # 주소 배정 (아직 밖에서 닿지 않는다)
week07/e4-l2policy.sh
week07/x1-l2-external.sh      # 광고 뒤 밖에서 요청
week07/e5-gateway-api.sh      # 다음 글
week07/e6-gateway.sh
week07/e7-tls.sh
week07/e8-weight.sh
week07/e9-redirect.sh
week07/e10-source-ip.sh
week07/cleanup.sh             # cleanup.sh gateway 는 Gateway API 리소스만
common/kind/down.sh
```

LB 풀은 kind 도커 네트워크(`x.y.0.0/16`)의 `x.y.255.200/29` 다. 다르면 `POOL_CIDR` 를 준다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그는 k3s 단일 노드, 여기는 kind 3노드. VM 에서 LB 주소에 닿으려면 L2 정책이 필요해 x1, E6 이 적용한다 |
| kube-proxy | 책 kind 설정은 kube-proxy 를 남기지만 여기서는 만들지 않는다 |
| Bookinfo | 블로그의 Istio release-1.11 매니페스트 이미지(1.16.2)는 amd64 전용이다. 책 저장소의 1.20.3(arm64 있음)을 쓴다 |
| E4 | 다중 노드라 책의 nodeSelector 가 worker 2대를 고른다 |
| E7 | VM 에 mkcert 가 없어 openssl 로 1일짜리 CA 를 만들고 끝나면 지운다 |
| E10 | 별도 컨테이너에서 보낸 요청도 본다 |
| 정리 | 블로그의 UID 대조 대신 라벨 `lab=cilium-w07` 을 확인한다 (전용 클러스터) |
| x1 | 블로그에 없는 확인. 주소 배정과 외부 요청 성공을 나눠 본다 |
| 만들지 않은 것 | 책의 gRPC(microservices-demo v0.10.3 은 amd64 전용), GAMMA, 헤더 수정 예제. 블로그 LAB 에 없다 |

gRPC 예제를 돌리려면 VM 의 Rosetta binfmt 로 amd64 에뮬레이션을 시도하거나 다중 아키텍처 gRPC 서버로 바꾼다. 둘 다 미검증이다.

## 이미지

| 이미지 | linux/arm64 |
| --- | --- |
| istio/examples-bookinfo-*:1.20.3 | 있음 |
| registry.k8s.io/gateway-api/echo-basic:v1.5.1 | 있음 |
| nicolaka/netshoot:v0.14 (digest 고정) | 있음 |

Gateway API CRD 는 v1.6.3 Standard 7종이다(Cilium v1.20.5 `Documentation/conf.py` 의 `gateway_api_version`, `go.mod`). 1.20 업그레이드 안내 본문에는 v1.6.1 이 언급된다.

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E10, x1, cleanup (E11A, E11B) | NOT RUN |

정적 검사만 했다. 예상값은 블로그와 책에서 가져온 것이고 실행 결과가 아니다.
