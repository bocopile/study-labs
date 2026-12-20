# 13주차: L7, FQDN 정책과 TLS 인터셉션 (책 13장)

kind 3노드(control-plane 1, worker 2, kube-proxy 유지)에서 HTTP 규칙, DNS 규칙, `toFQDNs`, TLS 인터셉션을 확인합니다. 본문은 블로그의 13장 1편(L7, DNS, FQDN)과 2편(TLS 인터셉션)이고, 본문의 LAB ID와 아래 표의 ID가 같습니다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN입니다. 스크립트는 `bash -n` 문법 검사와 매니페스트 YAML 파싱 등 정적 검사만 했고(STATIC ONLY) 본문에 적힌 예상 값은 책, 문서, 소스에서 나온 것이지 실행 결과가 아닙니다.

## 선행 조건과 환경

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| 환경 | B(노드가 여럿인 kind)와 D(클러스터 밖 통신). E2~E4, E6~E8은 D도 씁니다. 분류는 `INDEX.md`의 정의입니다 |
| VM | `cilium-book`. 3주차의 `cilium-lab`은 메모리 때문에 꺼 둡니다 |
| 클러스터 | kind 노드 3대(Kubernetes v1.33.4, `week13/kind.yaml`), 클러스터 이름 `kind`, context `kind-kind`. 같은 이름의 클러스터가 있으면 `up.sh`가 멈춥니다 |
| Helm 값 | `week13/values.yaml`: 터널 vxlan, kube-proxy 유지, `tls.secretSync.enabled=false`(E7용, 책의 직접 방식) |
| 소유자 | `cilium-w13`(`week13/lib-week.sh`의 `LAB_OWNER`). 객체의 주석 `study-labs.dev/owner`로 표시합니다. 표시 없는 같은 이름의 객체는 덮어쓰거나 지우지 않고 멈춥니다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있습니다. 저장소와 마운트 밖입니다 |
| 외부 접속 | E2(이미지), E3, E4(`cilium.io`, `docs.cilium.io`, `example.com` 접속), E6 후반, E7(`cert-manager`와 `trust-manager` OCI 차트, 외부 사이트), E8 |

## 가드

모든 스크립트가 `week13/lib-week.sh`를 통해 `week13/guard.sh`를 불러옵니다.

- `common/kind/lib.sh`의 `require_context`가 VM 이름(`lima-cilium-book`)과 context(`kind-kind`)를 확인합니다.
- `require_env_b`가 노드 3대와 Cilium 차트 1.20.5를 확인합니다. E1이 부릅니다(L7 프록시가 꺼져 있어도 설정을 읽어 보여 주는 실습이기 때문입니다).
- `require_l7`가 `require_env_b`에 더해 `enable-l7-proxy=true`를 확인합니다. E2, E3, E4, E6, E7, E8이 부릅니다.
- `require_tls_direct`가 `require_l7`에 더해 Helm 값 `tls.secretSync.enabled=false`를 확인합니다. E7이 부릅니다.
- `require_no_foreign_cnp`는 `owned_delete`가 정책을 지운 뒤에도 소유 표시 없는 `CiliumNetworkPolicy`가 남아 있으면 멈춥니다. 본문의 손 명령으로 만든 정책이 파드의 트래픽을 바꾼 채 결과가 섞이는 것을 막습니다.
- E8은 E6이 만든 네임스페이스 `w13-book`과 파드 `test`(소유 표시 있음)를 확인합니다.
- 이 가드는 읽기만 합니다. `cleanup.sh`는 `require_context`만 부릅니다(설정이 어긋난 클러스터도 지울 수 있게 하려는 것입니다).

## 실행 순서 (cilium-book VM 안, `study-labs/Cilium`)

```bash
common/kind/up.sh week13
```

| LAB ID | 스크립트 | 환경 | 쓰기 | 선행 | 본문 절 | 결과 이미지 |
| --- | --- | --- | --- | --- | --- | --- |
| 준비 | `common/kind/up.sh week13` | B | kind 클러스터 `kind`와 Cilium 1.20.5 설치 | 도커 | 1편 실습 클러스터의 Envoy | 없음 |
| LAB-13-E1 | `week13/e1-proxy.sh` | B | 읽기 전용 | 준비 | 1편 실습 클러스터의 Envoy는 어디에서 도나요? | 1편 1/6 |
| LAB-13-E2 | `week13/e2-http-403.sh` | B, D | `w13`, web, client, 정책 `web-http` | 준비 | 1편 403과 출처 IP는 어떻게 확인하나요? | 1편 2/6 |
| LAB-13-E6 | `week13/e6-book-http.sh` | B, D | `w13-book`, webserver, 파드 test와 other, 정책 | 준비 | 1편 같은 절(책의 예제) | 1편 3/6 |
| LAB-13-E3 | `week13/e3-dns.sh` | B, D | 파드 probe와 dnstest, 정책 `dns-only` | 준비 | 1편 허용하지 않은 이름과 점 없는 이름은 어떻게 보이나요? | 1편 4/6 |
| LAB-13-E4 | `week13/e4-fqdn.sh` | B, D | 파드 fqtest와 fqtest2, 정책 `fqdn-nodns`, `fqdn-egress` | E3 통과 | 1편 DNS 규칙을 빼면 무엇이 달라지나요? | 1편 5/6 |
| LAB-13-E8 | `week13/e8-book-cdn.sh` | B, D | 정책 `fqdn-egress`(`w13-book`) | E6 | 1편 FQDN 정책은 어떤 조건에서 뚫릴까요? | 1편 6/6 |
| LAB-13-E5 | `week13/cleanup.sh` | B | 삭제: `w13`, `w13-book`, 시험 CA와 인증서, cert-manager, trust-manager(소유 표시가 있는 것만) | 마지막 | 1편, 2편 정리 | 없음 |
| LAB-13-E7 | `week13/e7-book-tls.sh` | B, D | cert-manager, trust-manager, 시험 CA, 인증서, Secret, `tls-test` 파드, 정책 `client`, `cilium-secrets` 네임스페이스의 라벨 `secrets-namespace`(기존 객체의 필드라 복구 기록을 남기고 cleanup이 되돌립니다) | 준비 | 2편 인증서를 만들고 정책을 거는 순서 | 2편 2/2 |
| 수동(스크립트 없음) | 2편 첫 실습의 `kubectl get configmap`, `kubectl explain` | B | 읽기 전용 | 준비 | 2편 실습 클러스터는 어느 방식인가요? | 2편 1/2 |
| kind 정리 | `common/kind/down.sh` | B | kind 클러스터 `kind` 삭제(그 안의 모든 것) | 마지막 | 1편, 2편 정리 | 없음 |

- 1편의 본문 순서는 E1, E2, E6, E3, E4, E8, E5입니다. 위 표도 본문 순서이고 번호 순서(E1~E8)와 다릅니다. E6, E7, E8은 책 13장에서 이어 붙인 번호입니다(E6은 p268~p270, E7은 p282~p290, E8은 p281~p282).
- LAB-13-E5는 `cleanup.sh`이며 본문 1편과 2편의 정리 절이 호출합니다. 이전에는 본문이 `down.sh`만 안내했습니다.
- E7은 2편에 있고 2편은 1편에서 만든 클러스터를 이어서 쓸 수 있습니다. E7만 따로 실행하려면 `common/kind/up.sh week13`으로 클러스터를 먼저 만듭니다. E6이 없어도 됩니다.
- E8은 E6이 만든 `test` 파드가 있어야 합니다. E3, E4를 거쳐도 `w13`만 만지므로 `w13-book`의 파드는 유지됩니다(E3, E4 스크립트는 `NS_LAB`만 씁니다, 정적 확인).
- E7의 `tls-test` 파드와 정책 `client`는 E6의 `test` 파드와 라벨(`app.kubernetes.io/name`)이 겹치지 않게 합니다. 책의 파드와 정책 매니페스트는 둘 다 `test` 라벨을 쓰는데, 스크립트는 `sed`로 `tls-test`로 바꿔 적용하므로 `client` 정책이 E6의 `test` 파드의 egress를 바꾸지 않습니다. 원본 매니페스트 파일은 책에서 가져온 그대로입니다.
- 이전 번호 체계의 `LAB-13-01~05`(원고 `EXPERIMENTS-TODO.md`)와 `E1~E5`가 본문과 1:1이라던 이전 README의 설명은 현행이 아닙니다. 이 표가 현행입니다.
- 본문의 명령으로 직접 만든 객체(소유 표시가 없는 것)는 `cleanup.sh`가 건너뜁니다. 그때는 `common/kind/down.sh`를 씁니다. 한 클러스터에서는 스크립트와 손 명령 중 한 방식으로 이어 갑니다.
- 중간에 멈춘 뒤 다시 실행해도 같은 객체를 `owned_apply`로 갱신하므로 이어서 할 수 있습니다. 소유 표시 없는 같은 이름의 객체가 있으면 멈춥니다.
- E4는 `docs.cilium.io`가 `kind-worker`의 FQDN 캐시에 남아 있으면 멈춥니다. TTL이 끝난 뒤 다시 실행합니다.

## 공유 전 비식별화

증적 로그는 VM의 `LAB_EVIDENCE_DIR` 아래에 `week13-<스크립트>-<시각>-<임의 문자>.log`로 남습니다. 저장소에는 들어가지 않습니다. 블로그, 이슈, 채팅에 붙이기 전에 아래를 따릅니다.

| 로그에 있을 수 있는 것 | 나오는 스크립트 | 공유 전 처리 |
| --- | --- | --- |
| 시험 CA, `cilium.io` 인증서, 개인 키(PEM 블록), Secret의 `data` | 스크립트는 출력하지 않습니다. 손으로 `kubectl get secret -o yaml`이나 `-o json`을 실행해 같은 로그나 화면에 남겼을 때 | 그 로그와 화면은 공유하지 않고 지웁니다. 공유가 필요하면 Secret 이름과 키 이름(`jq 'keys'`)만 남깁니다 |
| `kubectl describe secret`, `curl -v`의 인증서 상세 | 손 명령 | `issuer:` 줄 같은 필요한 줄만 옮깁니다 |
| 파드, 노드, `CiliumInternalIP` 주소와 노드 이름 | E1, E2, E4, E8 | 공유용 요약에서는 주소를 `<IP>` 같은 합성 값으로 바꿉니다. 판정 줄(허용 또는 차단 표)과 응답 코드만 남기면 충분합니다 |
| 외부 사이트의 DNS 응답 IP | E3, E4, E8 | 같은 처리입니다 |

IP를 한꺼번에 바꾸는 예입니다(IPv4만, 결과를 눈으로 확인합니다).

```bash
sed -E 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<IP>/g' 입력.log > 공유용.log
```

- E7과 `cleanup.sh`는 끝에서 증적 디렉터리의 `week13-*.log`에 PEM 시작 줄(`-----BEGIN ... PRIVATE KEY-----`, `-----BEGIN CERTIFICATE-----`)이 있으면 파일 이름만 경고합니다. 내용은 출력하지 않습니다. 경고가 나오면 그 파일을 공유하지 않고 지웁니다.
- 이 시험 CA는 클러스터 안의 `cert-manager` 네임스페이스 Secret `root`에만 있고, `cilium.io` 인증서와 키는 `cilium-secrets`에 있습니다. 둘 다 `cleanup.sh` 또는 `common/kind/down.sh`로 사라집니다. 이 CA를 Mac이나 VM의 신뢰 저장소에 설치하지 않고 다른 클러스터에 가져가지 않습니다.
- 예상 값과 실제 출력을 구분하려고 증적 로그는 저장소 `evidence/`가 아니라 VM에 둡니다. `week13/evidence/`는 비어 있고 로그를 넣지 않습니다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그와 이 실습 모두 kind 3노드입니다(이전 README의 "블로그는 단일 노드"는 현행이 아닙니다). 책 저장소는 2노드입니다. E2는 서버와 클라이언트가 다른 노드, E4는 FQDN 캐시가 노드별이라 `kind-worker`에 고정합니다 |
| E2 출처 IP | 다중 노드라 어느 노드의 `CiliumInternalIP`인지 함께 출력해 기록합니다 |
| TPROXY 확인 | VM 셸이 아니라 `kind-worker` 컨테이너 안의 iptables |
| TLS 클러스터 | 책의 `tls/kind.yaml`, `cilium.yaml`은 kube-proxy 없이 `k8sServiceHost: localhost`를 씁니다. worker에는 localhost API 서버가 없으므로 가져오지 않고 kube-proxy를 남겼습니다 |
| TLS 매니페스트 | 책 지면(Secret 키 `trust-bundle.pem`, `originatingTLS.secret.key`, `kube-system`의 Certificate, kind Issuer)과 저장소 파일이 다릅니다. 저장소 파일을 썼습니다. v1.20.5 CRD에 `secret.key` 필드는 없습니다 |
| TLS 테스트 파드 | 파드 이름과 라벨을 `tls-test`로 바꿔 E6의 `test`와 겹치지 않게 합니다(위 설명) |

## 이미지

| 이미지 | 비고 |
| --- | --- |
| `nicolaka/netshoot:v0.14` | 태그만 고정했고 digest는 고정하지 않았습니다. arm64 지원은 이전 작성 때 조회한 기록이며 이번에 레지스트리에서 다시 확인하지 않았습니다 |
| `nginx:1.29.1`, `nginxinc/nginx-unprivileged:1.29.1`, `nginx/nginx-prometheus-exporter:1.5.0` | 같은 이유로 재확인하지 않았습니다 |
| cert-manager v1.19.0, trust-manager v0.20.2 | `tls_chart`가 버전을 고정합니다. `helm template` 확인은 이전 작성 때의 기록입니다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E8(`cleanup.sh`가 E5) | NOT RUN |
| `bash -n`(스크립트 10개), 매니페스트·kind·values YAML 파싱 | STATIC ONLY, 2026-12-19 |
| `week13/guard.sh`의 노드 수, 차트 버전, L7 프록시, `tls.secretSync` 확인 | NOT RUN(클러스터가 없어 실제 출력으로 확인하지 못했습니다) |
| `tls.secretSync.enabled=false`일 때 `terminatingTLS` Secret에 `ca.crt`가 함께 있을 때의 Envoy 동작 | 확인하지 않았습니다 |

예상값은 블로그와 책에서 가져온 것이고 실행 결과가 아닙니다. 값이 다르면 실제 출력을 기록하고 원인을 단정하지 않습니다.
