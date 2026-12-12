# 15주차: Hubble (책 15장)

kind 3노드, Cilium 1.20.5. Hubble 링 버퍼는 노드별이라 실습 Pod 를 `kind-worker` 에 두고 그 노드의 에이전트를 읽는다.

```bash
common/kind/up.sh week15
week15/e1-agent-hubble.sh
week15/e2-relay.sh
week15/e3-drop-json.sh
week15/e4-l7-stages.sh            # 외부 접속 필요. e5, e8 의 선행
week15/e5-metrics.sh              # 끝나면 메트릭을 되돌린다
week15/e8-book-redact-export.sh   # 끝나면 되돌린다. 에이전트 재시작
week15/e6-book-webshop.sh
UI_HOLD=1 week15/e7-book-ui.sh
week15/cleanup.sh
common/kind/down.sh
```

## LAB 번호

E1~E5 는 블로그와 1:1 이다. **E6(webshop 플로우, p308~311), E7(UI, p318), E8(redaction, exporter, p312, p317)은 블로그에 실습이 없어 이어 붙인 번호다.**

## amd64 전용 microservices-demo 의 대체

`gcp-microservices-demo.yaml` 의 이미지는 v0.10.3~v0.10.5 모두 config 아키텍처가 amd64 뿐이다(2026-12-12 조회). `manifests/webshop-arm64.yaml` 은 서비스 이름, 포트, `app` 라벨, 호출 방향만 흉내 낸 busybox 구성이다. gRPC 메서드와 실제 상점 화면은 재현하지 않는다. VM 의 Rosetta 로 원본을 돌리는 방법은 시험하지 않았다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그는 단일 노드. `Connected Nodes` 는 3/3, Relay 의 Max Flows 는 12285 가 기대값이다 |
| Relay 접속 | 블로그 방식(에이전트 안 hubble)과 책 방식(`cilium hubble port-forward`)을 둘 다 한다. VM 에는 hubble CLI 가 있다 |
| E2 | Relay 를 끄는 것은 `cleanup.sh` 에서 한다 |
| E3, E4 | 이미지 태그 고정(`nginx:1.29.1`, `curlimages/curl:8.16.0`). 고정 `sleep` 대신 가능한 곳은 `kubectl wait` |
| E5 | 복구와 잔여 확인을 스크립트가 끝에서 한다. 9965 는 노드 컨테이너 안에서 읽는다 |
| E7 | `cilium hubble enable --ui` 대신 Helm 값으로 켠다 |
| E8 | 1.20.5 차트는 책의 값에 없는 `hubble.export.static.enabled=true` 가 있어야 export 설정이 렌더된다(렌더로 확인) |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E8, cleanup | NOT RUN |

`bash -n`, YAML 파싱, CRD 스키마 대조, `helm template`, 이미지 arm64 조회만 했다.
