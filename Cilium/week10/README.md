# 10주차: L2 Announcements 와 BGP (책 10장)

kind 3노드(kube-proxy 없음)에서 L2 광고(E1~E6)와 BGP(E7~E9)를 따로 확인한다. 클라이언트(`w10-client`)와 FRR(`w10-frr`)은 kind 도커 네트워크의 컨테이너다. 이 문서의 모든 실습은 실행 전이며 상태는 NOT RUN이다. 스크립트가 출력하는 값과 블로그의 "예상"은 책, 문서, 소스에서 읽은 것이고 실행 결과가 아니다.

## 선행 조건

| 항목 | 값 |
| --- | --- |
| Cilium | 1.20.5 (`common/kind/env.sh`의 `CILIUM_VERSION`, 책은 v1.18 기준) |
| Kubernetes | kind 노드 이미지 `kindest/node:v1.33.4`(digest 고정), control-plane 1 + worker 2 |
| VM | `cilium-book` (Lima, Apple Silicon). 만드는 방법은 7주차 글과 `vm/cilium-book.yaml` |
| 환경 | B(다중 노드) + D(클러스터 밖 컨테이너 2개, 인터넷에서 이미지와 차트 받기) |
| 클러스터 | 이름 `kind`, context `kind-kind` 하나. 다른 주차의 `kind` 클러스터가 있으면 `up.sh`가 멈춘다 |
| 증적 | VM의 `$HOME/cilium-lab-evidence/`. `LAB_EVIDENCE_DIR`로 VM 안의 다른 절대 경로를 줄 수 있다 |

### 외부 통신(환경 D)

| 대상 | 무엇을 받는가 | 쓰는 스크립트 |
| --- | --- | --- |
| Docker Hub | `httpd:2.4`(kind 노드가 받음), `nicolaka/netshoot:v0.14` | E2, E3, E6(클라이언트가 없을 때), E8 |
| quay.io | `frrouting/frr:10.3.1` | E7 |
| helm.cilium.io | Cilium 차트(`cilium upgrade --version`이 받아 오는 것으로 읽었고 CLI 소스는 확인하지 않았다. 정리의 Helm 복원은 `common/settings.sh`가 `--repo`로 지정) | E2, E7, cleanup |
| kind 노드 이미지 | `kindest/node:v1.33.4` | `common/kind/up.sh` |

오프라인이나 제한된 네트워크에서는 끝까지 하지 못한다. FRR 컨테이너는 `--privileged`로 띄우므로 실습 VM 안에서만 한다.

## 실행 순서 (VM 안, `Cilium/`에서)

```bash
bash common/kind/up.sh week10
bash week10/e1-precheck.sh
bash week10/e2-l2-enable.sh
bash week10/e3-before-announce.sh
bash week10/e4-l2policy.sh
bash week10/e5-lease.sh
bash week10/e6-client.sh
bash week10/cleanup.sh          # L2 를 지운다. 또는 common/kind/down.sh 후 다시 up
bash week10/e7-bgp.sh
bash week10/e8-bgp-peers.sh
bash week10/e9-label.sh
bash week10/cleanup.sh
bash common/kind/down.sh
```

| ID | 스크립트 | 환경 | 쓰기 | 선행 |
| --- | --- | --- | --- | --- |
| LAB-10-E1 | `e1-precheck.sh` | B | 읽기 전용 | `up.sh week10` |
| LAB-10-E2 | `e2-l2-enable.sh` | B, D | Helm 값(L2 켜기), 풀 `l2-pool`, httpd, Service `httpd` | E1. BGP 자원이 있으면 중단 |
| LAB-10-E3 | `e3-before-announce.sh` | B, D | 컨테이너 `w10-client` 생성 | E2 |
| LAB-10-E4 | `e4-l2policy.sh` | B | 정책 `l2-policy` 1개 | E2 |
| LAB-10-E5 | `e5-lease.sh` | B | 읽기 전용 | E4 |
| LAB-10-E6 | `e6-client.sh` | B, D | `w10-client`의 VIP ARP 항목 삭제, 캡처 | E4 |
| LAB-10-E7 | `e7-bgp.sh` | B, D | Helm 값(BGP 켜기), 컨테이너 `w10-frr`, 풀 `bgp-pool`, `httpd-bgp`, BGP 자원 | L2 정책 없음(`cleanup.sh`) |
| LAB-10-E8 | `e8-bgp-peers.sh` | B, D | 읽기 전용(요청 한 번, 임시 컨테이너) | E7 |
| LAB-10-E9 | `e9-label.sh` | B, D | Advertisement 라벨 변경 뒤 원복 | E7 |
| 정리 | `cleanup.sh`, `common/kind/down.sh` | B, D | 삭제와 Helm 원복 | E6 뒤, 마지막 |

주소 배정(EXTERNAL-IP)과 요청 성공은 E3, E6, E8에서 따로 확인한다. L2 풀은 `x.y.255.200/29`(`POOL_CIDR`로 변경), BGP 풀은 서브넷 밖 `192.168.200.0/29`(`BGP_POOL_CIDR`)다. L2 풀은 kind 네트워크가 `/16`이 아니면 BLOCKED(종료 코드 3)이고, BGP 풀이 kind 서브넷 앞 두 옥텟과 같으면 BLOCKED다.

## 가드와 정리

- `guard.sh`(`lib.sh`가 source)의 `require_env_b`가 클러스터 이름 `kind`, `up.sh`가 적은 생성 기록과 현재 노드 ID, 노드 이름 셋, Cilium 차트 1.20.5를 확인한다. 어긋나면 실행을 거부한다. E2, E7은 `kube-proxy-replacement`가 `true`인지도 본다(값 형식은 6주차 가드와 같은 가정이고 이 환경에서 확인하지 않았다).
- 클러스터 객체는 `owned_apply`, `owned_delete`(`common/ownership.sh`)로 만들고 지운다. 소유 표시가 없는 같은 이름의 객체는 건드리지 않고, 삭제는 UID와 resourceVersion을 조건으로 건다.
- 컨테이너(`w10-client`, `w10-frr`)는 소유 라벨(`lab=cilium-w10`)과 만들 때 `docker run`이 돌려준 전체 ID를 `lab_state_dir`의 파일에 적는다. 지울 때 라벨과 기록된 ID가 모두 맞아야 하고, 맞지 않으면 건너뛰고 `cleanup.sh`가 종료 코드 1로 끝난다.
- Helm 값 변경은 `lab_change_helm`(복구 키 `l2`, `bgp`)과 `lab_restore_helm`(`common/settings.sh`)을 쓴다. `cleanup.sh`는 BGP, L2 순으로 되돌린다. 복원은 에이전트를 따로 재시작하지 않는다. 이어지는 E7이 재시작한다.
- E9는 라벨 변경 전 값을 `lab_change_metadata`로 저장하고 스크립트가 끝날 때(`trap`) 되돌린다. 중단되면 `cleanup.sh`가 `lab_restore_metadata`로 되돌린다.
- 정리는 `cleanup.sh`가 L2와 BGP 자원, 두 컨테이너, Helm 값을 맡고 `common/kind/down.sh`가 kind 클러스터를 지운다(생성 기록과 노드 ID가 맞을 때만). `cilium-book` VM은 남는다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| E3 | 광고 전 클라이언트 요청을 E3에서 한다(블로그 E6은 광고 뒤의 요청과 ARP 순서) |
| E4 | 책의 nodeSelector(control-plane 제외)와 `^eth0`을 그대로 쓴다 |
| E5 | 에이전트 상태와 로그는 Lease holder 노드의 에이전트에서 읽는다 |
| E6, E7 | 같은 L2 클라이언트와 FRR 위치를 kind 네트워크 컨테이너로 정했다 |
| E7 | BGP 노드는 책처럼 worker만(`DoesNotExist` control-plane). `localPort` 없음. 타이머, Graceful Restart, community, localPreference는 책 값 |
| E9 | 20초 한 번 대신 FRR 경로가 빠지는지 60초까지 본다 |
| 풀 | L2와 BGP 풀을 `announcement` 라벨로 나눴다 |
| failover | announcer 노드를 정지시키는 스크립트는 없어 순서는 실습하지 않는다 |
| 버전 | FRR 10.3.1. 책 10장 PDF 236~238쪽 범위의 출력(`frr version 10.3.1`)과 `docker run` 명령의 이미지 태그와 같다(2026-12-19 PDF 직접 확인). 8주차 README가 적는 "책 v8.2.2"는 이 주차의 확인과 다르다(8주차에서 확인할 일이다) |
| ASN | 10주차 FRR 템플릿은 로컬 ASN과 Cilium ASN이 모두 64512(iBGP)다. 8주차 FRR 템플릿과 공용하지 않는다 |
| `cilium-dbg bgp` | v1.20 업그레이드 노트는 이 조회를 deprecated로 두고 `cilium shell -- bgp/*`를 안내한다(2026-12-19 요약 도구로 확인). E8은 책과 같은 `cilium-dbg bgp peers`를 쓴다 |

## 이미지

`httpd:2.4`, `nicolaka/netshoot:v0.14`, `quay.io/frrouting/frr:10.3.1`(모두 digest 고정, linux/arm64 있음으로 적었으나 digest와 arm64 지원은 이번에 레지스트리에서 다시 확인하지 않았다).

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1(w10-r01) | `e1-precheck.sh` | control-plane 노드, KubeProxyReplacement, EnableL2Announcements |
| 2(w10-r02) | `e3-before-announce.sh` | EXTERNAL-IP, Lease 없음, client code=000 |
| 3(w10-r03) | `e4-l2policy.sh` | 정책 Status, Lease holder |
| 4(w10-r04) | `e5-lease.sh` | Lease, l2-announce, devices |
| 5(w10-r05) | `e6-client.sh` | ip route get, who-has와 is-at, http=200, MAC 대조 |
| 6(w10-r06) | `e7-bgp.sh` | show bgp summary, httpd-bgp EXTERNAL-IP |
| 7(w10-r07) | `e8-bgp-peers.sh` | bgp peers 열, 광고 경로, FRR 경로, 요청 |
| 8(w10-r08) | `e9-label.sh` | 경로 철회 관찰, peers, conditions, 이벤트 |

## 검증 상태

| 항목 | 상태 | 비고 |
| --- | --- | --- |
| E1~E9, cleanup | NOT RUN | VM과 클러스터에서 실행하지 않았다 |
| 가드의 거부 동작(다른 클러스터, 노드 불일치, 소유 불일치 컨테이너) | NOT RUN | VM이 필요하다 |
| E6의 `tcpdump` 출력 형식, E8의 `cilium bgp peers` 열, E9의 철회 시간 | NOT RUN | 블로그가 예상으로만 적었다 |
| `bash -n` (스크립트 12개, `guard.sh`, `lib.sh` 포함) | STATIC ONLY | 2026-12-19 통과 |
| 매니페스트 5개, `kind.yaml`, `values.yaml` YAML 파싱(`ruby` `YAML.load_stream`) | STATIC ONLY | 2026-12-19 통과(아래 확인). 스키마와 CRD 적용 검사는 하지 않았다 |
| `shellcheck` | NOT RUN | 개발 Mac에 설치돼 있지 않았다 |

`EXPECTED`와 예상 값은 실행 결과가 아니다.
