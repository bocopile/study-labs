# 16주차: 운영 (책 16장)

kind 3노드. 버전 두 개를 고정한다: **1.19.11 -> 1.20.5 업그레이드, 다시 1.19.11 로 롤백**(`lib-week.sh`). 요청 루프 Pod 의 로그로 중단 시간을 잰다.

```bash
# 1) 업그레이드와 롤백
CILIUM_VERSION=1.19.11 common/kind/up.sh week16
week16/e5-from-version.sh
week16/e3-probes.sh
week16/e6-upgrade.sh       # preflight + helm upgrade, 측정
week16/e8-rollback.sh      # helm rollback, 측정
week16/e6-upgrade.sh       # 이후 실습은 1.20.5 에서
# 2) 1.20.5 에서
week16/e1-release.sh
week16/e2-preflight-render.sh
week16/e4-agent-restart.sh
week16/e7-new-pods.sh
week16/b-e1-metrics-decl.sh
week16/b-e2-listeners.sh
week16/b-e3-mapmetrics.sh
week16/c-e0-precheck.sh
week16/c-e1-envoy.sh
week16/c-e2-dnsproxy.sh
week16/c-e3-l2.sh
week16/c-e4-bgp.sh
week16/cleanup.sh
common/kind/down.sh
```

## LAB 번호

| 파일 | LAB |
| --- | --- |
| `e1`~`e7` | 1편 LAB-16-E1~E7 |
| `e8-rollback.sh` | **블로그에 없다.** 롤백 실습으로 이어 붙인 LAB-16-E8 |
| `b-e1`~`b-e3` | 2편 LAB-16B-E1~E3 |
| `c-e0`, `c-e1`~`c-e4` | 3편 선행 상태 확인, LAB-16C-E1~E4 |

## 측정 방법

`client`(같은 노드), `client-x`(다른 노드), `client-l7`(다른 노드, L7 정책)이 0.2초 간격으로 새 연결을 만들고 `uptime초 상태코드`를 남긴다. 작업 시작부터 끝난 뒤 15초까지의 시도 수, 실패 수, 성공 사이 최장 간격을 낸다. 시간 초과가 1초라 그보다 짧은 끊김은 분해하지 못하고, 기존 연결의 단절은 보지 않는다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 환경 | 블로그는 k3s 단일 노드(E5, E6 은 새 VM `cilium-lab-up`). 여기는 kind 3노드 새 클러스터 |
| 설치 값 | 블로그의 `clusterPoolIPv4PodCIDRList` 대신 `values.yaml`(ipam kubernetes) |
| preflight | kube-proxy 를 남긴 클러스터라 `k8sServiceHost/Port` 를 넣지 않는다(ConfigMap 이 대체 모드일 때만 넣는다) |
| E4 | 1초 루프를 `kubectl exec` 로 도는 대신 Pod 명령으로 0.2초 루프. `/tmp` 파일 없음 |
| E6 | `helm repo add` 대신 `--repo` |
| 책 모니터링 | `monitoring-example.yaml`, Prometheus 값, `cilium connectivity test`, `sysdump` 실행은 만들지 않았다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E8, B-E1~E3, C-E0~E4, cleanup | NOT RUN |

`bash -n`, YAML 파싱, CRD 스키마 대조, `helm template`(1.19.11, 1.20.5), 이미지 arm64 조회만 했다. E2 의 preflight 객체와 upgradeCompatibility diff 는 작성 중 helm template 으로 기대와 맞는 것을 봤지만 스크립트를 VM 에서 실행한 것은 아니다.
