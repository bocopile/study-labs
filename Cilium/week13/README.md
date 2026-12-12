# 13주차: L7, FQDN 정책과 TLS 인터셉션 (책 13장)

kind 3노드, Cilium 1.20.5. `values.yaml` 은 `tls.secretSync.enabled=false`(E7 용)를 더했다.

```bash
common/kind/up.sh week13
week13/e1-proxy.sh
week13/e2-http-403.sh
week13/e3-dns.sh          # 외부 접속 필요
week13/e4-fqdn.sh         # e3 의 외부 접속 확인이 통과해야 한다
week13/e6-book-http.sh
week13/e7-book-tls.sh     # cert-manager, trust-manager 설치
week13/e8-book-cdn.sh     # e6 뒤. 관찰만
week13/cleanup.sh         # LAB-13-E5. CA, 인증서, cert-manager 까지 지운다
common/kind/down.sh
```

## LAB 번호

E1~E5 는 블로그와 1:1 이다(E5 는 `cleanup.sh`). **E6~E8 은 블로그 본편에 없고 책에서 이어 붙인 번호다**(블로그는 TLS 를 후속 글로 넘겼다).

| LAB | 책 내용 |
| --- | --- |
| E6 | HTTP method/path, egress host 규칙 (p268~270) |
| E7 | TLS 인터셉션 (p282~290, `chapter13/tls`) |
| E8 | CDN 을 이용한 FQDN 우회 (p281~282) |

CA 와 인증서는 실행할 때 cert-manager 가 클러스터 안에서 만든다. 저장소와 evidence 에는 키가 없고(Secret 은 키 이름만 출력), cleanup 이 지운다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그는 단일 노드, 책 저장소는 2노드, 여기는 3노드. E2 는 서버와 클라이언트가 다른 노드, E4 는 FQDN 캐시가 노드별이라 `kind-worker` 에 고정 |
| E2 출처 IP | 다중 노드라 어느 노드의 CiliumInternalIP 인지 함께 출력해 기록한다 |
| TPROXY 확인 | VM 셸이 아니라 `kind-worker` 컨테이너 안의 iptables |
| TLS 클러스터 | 책의 `tls/kind.yaml`, `cilium.yaml` 은 kube-proxy 없이 `k8sServiceHost: localhost` 를 쓴다. worker 에는 localhost API 서버가 없으므로 가져오지 않고 kube-proxy 를 남겼다 |
| TLS 매니페스트 | 책 지면(Secret 키 `trust-bundle.pem`, `originatingTLS.secret.key`, kube-system 의 Certificate, kind Issuer)과 저장소 파일이 다르다. 저장소 파일을 썼다. v1.20.5 CRD 에 `secret.key` 필드는 없다 |
| 클라이언트 이름 | TLS 테스트 Pod 는 E6 의 `test` 와 겹치지 않게 `tls-test` |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E8, cleanup | NOT RUN |

`bash -n`, YAML 파싱, CRD 스키마 대조, `helm template`(cilium, cert-manager v1.19.0, trust-manager v0.20.2), 이미지 arm64 조회만 했다. `terminatingTLS` Secret 에 `ca.crt` 가 함께 있을 때 Envoy 동작은 확인하지 않았다.
