# 7주차: Ingress와 Gateway API (책 7장)

kind 3노드(control-plane 1, worker 2, kube-proxy 없음)에서 Ingress가 만드는 객체, 주소 배정과 L2 응답, Gateway API를 확인합니다. 본문은 블로그의 7장 1편(Ingress)과 2편(Gateway API)이고, 본문의 LAB ID와 아래 표의 ID가 같습니다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN입니다. 스크립트는 `bash -n` 문법 검사와 매니페스트 YAML 파싱만 했고(STATIC ONLY) 본문에 적힌 예상 값은 책과 소스에서 나온 것이지 실행 결과가 아닙니다.

## 선행 조건과 환경

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`CILIUM_VERSION`, 책은 v1.18 기준) |
| 환경 | B(노드가 여럿인 kind)와 D(클러스터 밖 통신). E3, E5, E6, E8, E10, X1은 D도 씁니다. 분류는 `INDEX.md`의 정의입니다 |
| VM | `cilium-book`(Ubuntu 26.04 arm64, CPU 8, 메모리 24GiB, 디스크 100GiB). 3주차의 `cilium-lab`은 메모리 때문에 꺼 둡니다 |
| 클러스터 | kind 노드 3대(Kubernetes v1.33.4, `week07/kind.yaml`), 클러스터 이름 `kind`, context `kind-kind`. 같은 이름의 클러스터가 있으면 `up.sh`가 멈춥니다 |
| 도구 | VM 안에 Docker, kind v0.30.0, kubectl v1.33.4, Helm v3.19.0, Cilium CLI v0.20.3, `jq`(`common/kind/env.sh`, `vm/cilium-book.yaml`). E7이 쓰는 `openssl`은 VM 설치 목록에 없고 이미지에 들어 있는지 확인하지 않았습니다. 없으면 E7이 BLOCKED(종료 코드 3)로 멈춥니다 |
| 소유자 | `cilium-w07`(`week07/lib.sh`의 `LAB_OWNER`). 객체의 주석 `study-labs.dev/owner`로 표시합니다. 표시 없는 같은 이름의 객체는 덮어쓰거나 지우지 않고 멈춥니다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있습니다 |

환경 D에서 필요한 외부 접근은 이미지(Docker Hub의 `istio/examples-bookinfo-*`와 `nicolaka/netshoot`, registry.k8s.io의 echo-basic)와 `raw.githubusercontent.com`(Gateway API CRD v1.6.3, echo 앱 매니페스트), 그리고 kind Docker 네트워크에 붙이는 별도 클라이언트 컨테이너입니다. 오프라인에서는 E5, E8이 실패합니다.

## 가드

모든 스크립트가 `week07/lib.sh`를 통해 `week07/guard.sh`를 불러옵니다.

- `common/kind/lib.sh`의 `require_context`가 VM 이름(`lima-cilium-book`)과 context(`kind-kind`)를 확인합니다.
- `require_env_b`가 노드 3대, Cilium 차트 1.20.5, `kube-proxy-replacement=true`를 확인하고 어긋나면 실행을 거부합니다. 모든 실습 스크립트(E1~E10, X1)가 시작할 때 부릅니다.
- 선행 객체가 필요한 스크립트는 이름과 소유 표시를 함께 확인합니다. 예를 들어 E2는 Ingress `basic-ingress`, X1은 풀 `lab-pool`과 Service 주소, E6은 GatewayClass `cilium`, E8~E10은 Gateway `my-gateway`의 주소를 확인합니다.
- 이 가드는 읽기만 합니다. `cleanup.sh`는 `require_context`만 부릅니다(설정이 어긋난 클러스터도 지울 수 있게 하려는 것입니다).

## 실행 순서 (cilium-book VM 안, `study-labs/Cilium`)

```bash
common/kind/up.sh week07
```

| LAB ID | 스크립트 | 환경 | 쓰기 | 선행 | 본문 절 | 결과 이미지 |
| --- | --- | --- | --- | --- | --- | --- |
| 준비 | `common/kind/up.sh week07` | B | kind 클러스터 `kind`와 Cilium 1.20.5 설치 | 도커 | 1편 실습 환경 | 1편 1/5 |
| LAB-07-E1 | `week07/e1-ingress.sh` | B, D | Helm 값(Ingress, L2 광고), `w7`, Bookinfo, Ingress | 준비 | 1편 Ingress 기능 켜고 적용하기 | 1편 2/5 |
| LAB-07-E2 | `week07/e2-objects.sh` | B | 읽기 전용 | E1 | 1편 만들어진 객체와 이름 읽기 | 1편 3/5 |
| LAB-07-E3 | `week07/e3-pool.sh` | B, D | 풀 `lab-pool` | E1 | 1편 풀을 적용해 주소 받기 | 1편 4/5 |
| LAB-07-E4 | `week07/e4-l2policy.sh` | B | 읽기 전용 | 준비 | 1편 L2 정책을 적용해 ARP에 응답하기 | 1편 5/5(X1과 함께) |
| LAB-07-X1 | `week07/x1-l2-external.sh` | B, D | L2 정책 `lab-l2` | E3 | 같은 절 | 1편 5/5 |
| LAB-07-E5 | `week07/e5-gateway-api.sh` | B, D | CRD 7종, Helm 값(Gateway API). 앱과 풀이 없으면 만듭니다 | 준비(1편을 건너뛰어도 됩니다) | 2편 CRD 7종 설치하고 활성화하기 | 2편 1/6 |
| LAB-07-E6 | `week07/e6-gateway.sh` | B, D | Gateway, HTTPRoute 둘, L2 정책 | E5 | 2편 Gateway와 HTTPRoute 두 개를 적용해 조건 읽기 | 2편 2/6 |
| LAB-07-E7 | `week07/e7-tls.sh` | B | Secret `demo-cert`, TLS Gateway. 인증서 파일은 임시 디렉터리에 만들고 끝에서 지웁니다 | E6 | 2편 인증서를 만들어 TLS Gateway 붙이기 | 2편 3/6 |
| LAB-07-E8 | `week07/e8-weight.sh` | B, D | echo 앱, HTTPRoute `load-balancing-route`, 요청 1000회 | E6 | 2편 50/50 분포 세기 | 2편 4/6 |
| LAB-07-E10 | `week07/e10-source-ip.sh` | B, D | 읽기 전용(요청만 보냅니다) | E8 | 2편 백엔드는 어떤 출발지 헤더를 받나요? | 2편 5/6 |
| LAB-07-E9 | `week07/e9-redirect.sh` | B | HTTPRoute `redirect-demo` | E6 | 2편 상태 코드와 Location 읽기 | 2편 6/6 |
| LAB-07-E11A | `week07/cleanup.sh` | B | 삭제: `w7`, 풀, L2 정책(소유 표시가 있는 것만) | 마지막 | 1편 실습 정리 | 없음 |
| LAB-07-E11B | `week07/cleanup.sh gateway` | B | 삭제: Gateway, Route, Secret, echo 앱(소유 표시가 있는 것만) | 마지막 | 2편 실습 정리 | 없음 |
| kind 정리 | `common/kind/down.sh` | B | kind 클러스터 `kind` 삭제(그 안의 모든 것) | 마지막 | 두 편의 실습 정리 | 없음 |

- 2편의 본문 순서는 E10이 E9보다 앞입니다(E10이 echo 앱을 쓰는 E8의 연장이기 때문입니다). 위 표도 본문 순서입니다. E9는 E6만 있으면 되고 E10은 E8이 있어야 합니다.
- E4는 노드 라벨만 읽습니다. L2 정책을 적용하고 클러스터 밖에서 요청을 보내는 것은 X1입니다. 본문 1편은 둘을 연달아 실행하게 합니다.
- 이전 번호 체계의 `LAB-07-01~08`(원고 `EXPERIMENTS-TODO.md`)은 위 ID와 다릅니다. 이 표가 현행입니다.
- E11A와 E11B는 둘 다 `cleanup.sh` 하나입니다. 인자 `gateway`를 주면 Gateway API 리소스만 지웁니다. 어느 쪽도 Helm 값과 CRD는 되돌리지 않고 클러스터를 지워야 사라집니다.
- 본문의 명령으로 직접 만든 객체(소유 표시가 없는 것)는 `cleanup.sh`가 건너뜁니다. 그때는 `common/kind/down.sh`를 씁니다.
- 중간에 멈춘 뒤 다시 실행해도 같은 객체를 `owned_apply`로 갱신하므로 이어서 할 수 있습니다. 소유 표시 없는 같은 이름의 객체가 있으면 멈춥니다.

LB 풀은 kind Docker 네트워크(`x.y.0.0/16`)의 `x.y.255.200/29`입니다. 네트워크가 /16이 아니면 `BLOCKED`(종료 코드 3)로 멈추므로 `POOL_CIDR`로 겹치지 않는 /29를 줍니다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 3주차의 `cilium-lab`은 k3s 단일 노드이고 여기는 kind 3노드입니다. VM에서 LB 주소에 닿으려면 L2 정책이 필요해 X1, E6이 적용합니다 |
| kube-proxy | 책 kind 설정은 kube-proxy를 남기지만 여기서는 만들지 않습니다 |
| Bookinfo | Istio release-1.11 매니페스트의 이미지(1.16.2)는 amd64 전용이라 책 저장소의 1.20.3 태그를 씁니다. arm64 지원은 이전 작성 때의 기록이며 이번에 레지스트리에서 다시 확인하지 않았습니다 |
| E4 | 다중 노드라 책의 `nodeSelector`가 worker 2대를 고릅니다 |
| E7 | VM에 mkcert가 없어 `openssl`로 1일짜리 CA를 만들고 끝나면 파일을 지웁니다 |
| E10 | VM에서 보낸 요청에 더해 kind 네트워크의 별도 컨테이너에서 보낸 요청도 봅니다 |
| 정리 | 블로그가 책의 UID 대조 대신 소유 표시(`study-labs.dev/owner=cilium-w07`)와 UID를 확인합니다 |
| X1 | 책에 없는 확인입니다. 주소 배정과 외부 요청 성공을 나눠 봅니다. 본문 1편이 호출합니다 |

## 만들지 않은 것 (NOT RUN, 스크립트 없음)

- 책의 gRPC 예제: microservices-demo v0.10.3이 amd64 전용이라 이 arm64 VM에서 돌리지 않았습니다(이전 작성 때의 기록, 이번에 재확인하지 않음). 본문 2편의 GRPCRoute 절은 구조 예시 YAML만 있고 저장소에 매니페스트가 없습니다.
- GAMMA 예제와 헤더 수정 예제, Ingress TLS 예제, BackendTLSPolicy, Hubble의 `--http-header` 필터. 본문은 책과 문서의 설명만 쓰고 실행 블록이 없습니다.
- gRPC 예제를 돌리려면 VM의 Rosetta binfmt로 amd64 에뮬레이션을 시도하거나 다중 아키텍처 gRPC 서버로 바꿔야 합니다. 둘 다 미검증입니다.

## 이미지

| 이미지 | linux/arm64 |
| --- | --- |
| `istio/examples-bookinfo-*:1.20.3` | 있음(이전 기록, 미재확인) |
| `registry.k8s.io/gateway-api/echo-basic:v1.5.1` | 있음(이전 기록, 미재확인) |
| `nicolaka/netshoot:v0.14@sha256:7f08...d09a2` | 있음(`lib.sh`의 `NETSHOOT`. digest는 5주차 매니페스트에서 가져왔고 레지스트리에서 다시 확인하지 않았습니다) |

Gateway API CRD는 v1.6.3 Standard 7종입니다(Cilium v1.20.5의 `Documentation/conf.py` `gateway_api_version`과 `go.mod`). 같은 버전의 업그레이드 안내 본문에는 최소 v1.6.1이 쓰여 있고, 본문 2편 표가 둘을 구분합니다. echo-basic 이미지의 v1.5.1은 CRD 버전과 무관한 앱 이미지 태그입니다.

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E10, X1, E11A, E11B(`cleanup.sh`) | NOT RUN |
| `bash -n`(스크립트 14개), 매니페스트·kind·values YAML 파싱 | STATIC ONLY, 2026-12-19 |
| `week07/guard.sh`의 노드 수, 차트 버전, KPR 확인 | NOT RUN(클러스터가 없어 실제 출력으로 확인하지 못했습니다) |

예상값은 블로그와 책에서 가져온 것이고 실행 결과가 아닙니다. 값이 다르면 실제 출력을 기록하고 원인을 단정하지 않습니다.
