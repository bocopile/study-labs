# 9주차: Cluster Mesh (책 9장)

환경 C(다중 클러스터). `cilium-book` VM 안에 kind 클러스터 3개(red, green, blue. 각 3노드)를 만들고 Cilium 1.20.5로 메시를 묶는다. 이 주차만 클러스터를 여러 개 띄운다. 블로그: `study/cilium/week9/BLOG.md`(2026-12-19 개편판).

| 클러스터 | cluster.id | 풀 CIDR |
| --- | --- | --- |
| red | 1 | 10.1.0.0/16 |
| green | 2 | 10.2.0.0/16 |
| blue | 3 | 10.3.0.0/16 |

## 환경과 버전

| 항목 | 값 |
| --- | --- |
| 환경 | C. `cilium-book` VM(Lima) 안의 kind 3클러스터, 9노드. 3주차의 `cilium-lab`(k3s)이 아니다 |
| 버전 | Cilium 1.20.5, cilium-cli v0.20.3, kind v0.30.0, 노드 이미지 kindest/node v1.33.4(digest 고정). 값은 `common/kind/env.sh` |
| 라우팅 | VXLAN 터널. 세 클러스터가 같은 Docker `kind` 네트워크에 있어 노드 IP로 직접 통신한다고 가정한다(실행 전 미확인) |
| kube-proxy replacement | values 파일이 지정하지 않는다. v1.20.5 차트 기본값은 `"false"`(values.yaml, 2026-12-19 확인). kind.yaml 도 kube-proxy 를 끄지 않는다. 실제 값은 e2 가 출력한다 |
| 자원 | VM 24GiB(`vm/cilium-book.yaml`). 9노드와 clustermesh-apiserver 3개의 메모리는 `up.sh` 출력으로 본다 |

## LAB ID와 스크립트

블로그 본문 순서는 e8 다음 e7이다. 아래 표와 실행 순서도 같다.

| LAB ID | 성격 | 스크립트 | 선행 | 블로그 절 |
| --- | --- | --- | --- | --- |
| LAB-09-E0 | 준비(쓰기) | `up.sh` | 다른 주차 클러스터 삭제 | 세 클러스터는 어떤 값으로 출발하나요? |
| LAB-09-E1 | 읽기 | `e1-identity.sh` | E0 | 같은 절 |
| LAB-09-E2 | 읽기 | `e2-mesh-defaults.sh` | E0 | 같은 절 |
| LAB-09-E3 | 쓰기, 실패를 보는 실습 | `e3-mesh-connect.sh` | E0 | CA를 맞추지 않고 메시를 켜면 어디서 실패하나요? |
| LAB-09-E4 | 쓰기 | `e4-ca-bundle.sh` | E3 | CA 번들을 배포하면 붙나요? |
| LAB-09-E5 | 쓰기 | `e5-global-service.sh` | E4 | 응답하는 클러스터는 affinity에 따라 어떻게 바뀌나요? |
| LAB-09-E6 | 읽기 | `e6-state-propagation.sh` | E5 | 원격의 상태는 red의 에이전트에 들어왔나요? |
| LAB-09-E8 | 쓰기, 관찰 | `e8-cache-ttl.sh` | E5 | `cacheTTL`이 지나면 원격 백엔드가 빠지나요? |
| LAB-09-E7 | 쓰기(red의 nginx 삭제) | `e7-global-policy.sh` | E5 | frontend만 원격 nginx에 닿나요? |
| LAB-09-E9 | 정리(삭제) | `cleanup.sh`(e5, e7 자원), `down.sh`(클러스터) | | 실습 정리 |

```bash
# cilium-book VM 안, Cilium/ 에서. 다른 주차 클러스터는 먼저 지운다
week09/up.sh                 # 클러스터마다 메모리를 출력한다
week09/e1-identity.sh
week09/e2-mesh-defaults.sh
week09/e3-mesh-connect.sh    # CA 를 맞추지 않아 실패하는 것을 본다
week09/e4-ca-bundle.sh       # CONNECTIVITY=1 이면 connectivity test 까지
week09/e5-global-service.sh
week09/e6-state-propagation.sh
week09/e8-cache-ttl.sh       # e7 보다 먼저. e7 이 red 의 nginx 를 지운다
week09/e7-global-policy.sh
week09/cleanup.sh            # e5, e7 이 만든 리소스만
week09/down.sh               # 클러스터와 메시 설정 전부
```

e7을 e8보다 먼저 했다면 e5를 다시 한다(red의 nginx가 돌아온다). 2개 구성에서는 e8이 선행 확인(끊기 전 백엔드가 1개 이상)으로 멈추므로 설정을 바꾸기 전에 알 수 있다.

메모리가 모자라면 `export CLUSTERS="red green"` 으로 2개만 쓴다. 허용하는 값은 `red green`과 `red green blue` 둘뿐이다(`guard.sh`). 이때 e5, e8은 blue 자리에 red를 쓰고 e7의 서버는 green만 쓴다. 2개로 줄였다는 사실을 evidence와 이 표에 적는다. 블로그의 직접 입력 블록은 세 클러스터를 전제로 한다. 스크립트 시작 context는 `kind-red`다.

## 가드와 소유

- `guard.sh`: 클러스터 이름 집합과 순서, `kind-red` context, 클러스터마다 (1) kubeconfig context, (2) kind 클러스터, (3) `up.sh`가 적어 둔 노드 Docker ID와 현재 노드 ID의 일치, (4) `<이름>-control-plane` 노드, (5) Cilium `cluster-name`을 확인한다. 하나라도 어긋나면 멈춘다. 확인은 읽기만 한다.
- 만든 리소스는 `study-labs.dev/owner` 주석(소유자 `cilium-week09`)을 달고, `cleanup.sh`는 소유 표시와 UID가 맞을 때만 지운다. 표시가 없는 같은 이름의 리소스는 지우지 않는다.
- `down.sh`는 `common/kind/down.sh`를 클러스터마다 부른다. 생성 기록의 노드 Docker ID가 현재와 같을 때만 `kind delete cluster`를 한다.
- e3, e4, e8은 `cilium upgrade --reuse-values`로 Helm 값을 바꾼다. e8은 끝에서 `cacheTTL`을 되돌리지만 e3, e4의 메시 설정과 CA 번들은 `cleanup.sh`가 되돌리지 않는다. `down.sh`로 클러스터를 지운다.
- CA 인증서와 메시 값 파일은 실행할 때 `mktemp` 폴더에 만들고 지운다. 저장소에는 인증서와 키가 없다. e4는 공개 인증서(`ca.crt`)만 읽는다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 실습 ID | 2026-12-19 개편 전 블로그에는 E1, E2만 있었다. E3~E8은 후속 예정 표를 옮긴 ID이고 이제 블로그 본문과 위 표가 정의한다. E0, E9는 준비와 정리의 이름이다 |
| 환경 | 이전 판은 k3s 단일 노드(`default`, ID 0, 10.42.0.0/16)를 전제했다. 여기는 kind 3클러스터이고 예상값을 클러스터별 값으로 바꿨다 |
| 버전 | 책은 1.18, 여기는 1.20.5. 1.19부터 정책이 기본으로 로컬 클러스터만 고른다 |
| 설치 | 책은 helm, 여기는 `common/kind/up.sh`(cilium-cli)와 `cilium upgrade --reuse-values` |
| 인증서 생성 | 책은 cronJob, 여기는 차트 기본(helm). `authMode: cluster`는 책과 같다 |
| 05-patch-sever-cert.sh | 1.18.5 이전 버그용이라 넣지 않았다. 1.18.5 릴리스 노트에 CA 번들을 무시하던 문제의 수정 항목이 있다(PR 42726, 2026-12-19 GitHub API로 확인) |
| 시험 Pod | 책은 `kubectl run -it --rm`, 여기는 이름 있는 Pod와 `exec` |
| 메시 값의 `id` | 책 스크립트는 클러스터 항목에 `id`를 넣지만 차트 템플릿이 읽지 않아 뺐다 |
| 이미지 | nginx-unprivileged, alpine, netshoot을 태그와 digest로 고정했다. digest를 레지스트리에서 다시 확인하지는 않았다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E0~E9 | NOT RUN |

정적 검사만 했다(`bash -n`, YAML 파싱). 예상값은 블로그, 책, 차트에서 가져온 것이고 실행 결과가 아니다. 가드는 실행해 보지 않았다.
