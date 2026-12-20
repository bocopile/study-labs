# 12주차 책 확장 예제 (환경 B, kind 3노드)

kind 전제, 모두 NOT RUN입니다(`bash -n`과 YAML 파싱만 했습니다). E8~E15는 *Cilium: Up & Running* 12장의 예제를 3노드 kind 클러스터에서 따라 해 보는 확장입니다. 본문이 호출하지 않는 보존 예제이고, 단일 노드 `cilium-lab`의 본편(E1~E7)과 환경이 다릅니다. 2편의 마지막 절이 어느 본문 절의 확장인지 보여 줍니다.

| 항목 | 값 |
| --- | --- |
| 환경 B | `cilium-book` VM 안의 kind 3노드(Kubernetes v1.33.4, kindest/node 이미지는 `kind.yaml`에 digest 고정), Cilium 1.20.5, 터널 모드(vxlan), cluster-pool이 아닌 `ipam.mode: kubernetes`(`values.yaml`) |
| 소유자 | `cilium-w12`(`lib-week.sh`). 본편과 같은 값이지만 클러스터가 달라 겹치지 않습니다 |
| 가드 | `guard.sh`의 `require_book_env`(VM, context `kind-kind`, 생성 기록의 노드 ID, 노드 3대, 차트 1.20.5), `require_book_base`(E8이 만든 네임스페이스와 Pod의 소유 표시) |
| 이미지 | `nicolaka/netshoot:v0.14`(태그만), nginx-unprivileged 1.29.1, nginx-prometheus-exporter 1.5.0, busybox 1.36. digest는 고정하지 않았고 다시 확인하지 않았습니다 |
| 출처 | 매니페스트 일부는 isovalent/cilium-up-and-running @ a18436f(MIT)에서 가져온 것이고 파일 머리에 적혀 있습니다 |

## 준비와 실행

```bash
# cilium-book VM 안, 작업 디렉터리는 Cilium/
bash common/kind/up.sh week12/extra
bash week12/extra/e8-book-from-endpoints.sh
```

E8부터 E15까지 번호순으로 실행합니다. `up.sh`는 `kind`라는 클러스터가 이미 있으면 멈춥니다. E9~E15는 E8이 만든 `w12-book`, `metrics` 네임스페이스와 Pod의 소유 표시를 먼저 확인하고 없으면 멈춥니다.

| LAB ID | 스크립트 | 쓰기 | 책 | 확장하는 본문 절 |
| --- | --- | --- | --- | --- |
| LAB-12-E8 | `e8-book-from-endpoints.sh` | 네임스페이스 2개, webserver 3 replica, 클라이언트 3개, 정책 1개 | p244~254 | 2편: `fromEndpoints`는 누구를 고르나요? |
| LAB-12-E9 | `e9-book-and-or.sh` | 정책 교체 | p254~256 | 2편: 하이픈 하나가 AND를 OR로 바꾸는 이유는 무엇일까요? (환경 A의 LAB-12B-E1과 같은 질문, 클라이언트가 별도 Pod) |
| LAB-12-E10 | `e10-book-egress.sh` | egress 빈 규칙, `enableDefaultDeny: false` 정책 | p246~248 | 앞 글: default deny는 언제 켜지고, 어떤 트래픽은 평가되지 않나요? |
| LAB-12-E11 | `e11-book-clusterwide.sh` | CCNP `clusterwide-metrics`(종료 때 삭제) | p257~258 | 2편: 모든 네임스페이스에 한 번에 걸려면 어떻게 하나요? |
| LAB-12-E12 | `e12-book-entity.sh` | kube-system의 CoreDNS 정책, CCNP `kube-api-deny`(종료 때 삭제). CoreDNS 정책을 잠시 적용합니다 | p258~261, p265 | 2편: entity 절과 deny 절 |
| LAB-12-E13 | `e13-book-cidr.sh` | `toCIDR` 정책. 외부 접속(1.1.1.1, 1.0.0.1)이 필요합니다 | p263~264 | 2편: 클러스터 밖 주소는 CIDR로 어떻게 허용하나요? |
| LAB-12-E14 | `e14-book-deny.sh` | deny 정책 | p265~266 | 2편: 허용과 거부가 충돌하면 어느 쪽이 이길까요? |
| LAB-12-E15 | `e15-book-invalid-sa.sh` | 무효 정책, ServiceAccount 선택 정책, Pod `sa-client` | p249~250, p261~263 | 2편: YAML은 적용됐는데 정책이 먹지 않으면 어디를 보나요? (ServiceAccount 선택은 본문에 대응 절이 없습니다) |
| LAB-12 kind 정리 | `cleanup.sh` | 삭제 | | 소유 표시가 있는 객체만 지웁니다 |

`expect`(lib-week.sh)는 "차단" 판정에 curl 종료 코드 28과 같은 시도의 Hubble `POLICY_DENIED` 이벤트(출발 IP, 출발 포트, 목적 IP·포트 일치)를 함께 요구합니다. 일치하는 이벤트가 없으면 `timeout-unconfirmed`이며 차단으로 세지 않습니다. Service 이름으로 보낸 요청은 Service 주소와 EndpointSlice 백엔드를 모두 후보로 봅니다.

## 정리

- 객체만 지우려면 `bash week12/extra/cleanup.sh`. 소유 표시(`cilium-w12`)가 있는 것만 지우고 UID와 resourceVersion을 삭제 조건으로 겁니다. 소유 표시가 없는 같은 이름의 객체는 건너뜁니다.
- 클러스터를 지우려면 `bash common/kind/down.sh`. 생성 기록의 노드 ID가 현재 노드와 맞을 때만 지웁니다.

## 증적과 공유

로그는 본편과 같이 `record`가 그대로 저장합니다. 공유 전 [../README.md](../README.md)의 마스킹 절차를 따릅니다. E13은 외부 주소로 요청하고, E12는 CoreDNS의 외부 이름 해석도 시험하므로 로그에 외부 주소가 들어갑니다.
