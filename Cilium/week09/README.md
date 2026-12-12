# 9주차: Cluster Mesh (책 9장)

kind 클러스터 3개(red, green, blue. 각 3노드)를 만들고 Cilium 1.20.5로 메시를 묶는다. 이 주차만 클러스터를 여러 개 띄운다.

| 클러스터 | cluster.id | 풀 CIDR |
| --- | --- | --- |
| red | 1 | 10.1.0.0/16 |
| green | 2 | 10.2.0.0/16 |
| blue | 3 | 10.3.0.0/16 |

```bash
# cilium-book VM 안, Cilium/ 에서. 다른 주차 클러스터는 먼저 지운다
week09/up.sh                 # 클러스터마다 메모리를 출력한다
week09/e1-identity.sh
week09/e2-mesh-defaults.sh
week09/e3-mesh-connect.sh    # CA 를 맞추지 않아 실패하는 것을 본다
week09/e4-ca-bundle.sh       # CONNECTIVITY=1 이면 connectivity test 까지
week09/e5-global-service.sh
week09/e6-state-propagation.sh
week09/e7-global-policy.sh
week09/e8-cache-ttl.sh
week09/cleanup.sh
week09/down.sh
```

메모리가 모자라면 `export CLUSTERS="red green"` 으로 2개만 쓴다. 이때 e5, e7, e8은 blue 자리에 red를 쓴다(e7의 서버는 green만). 2개로 줄였다는 사실을 evidence와 이 표에 적는다. 스크립트 시작 context는 `kind-red`다.

CA 인증서와 메시 값 파일은 실행할 때 `mktemp` 폴더에 만들고 지운다. 저장소에는 인증서와 키가 없다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 실습 ID | 블로그에는 E1, E2만 있다. E3~E8은 블로그의 "후속 예정" 표를 옮긴 새 ID다 |
| E1, E2 환경 | 블로그는 k3s 단일 노드(`default`, ID 0, 10.42.0.0/16), 여기는 kind 3클러스터다. 예상값을 클러스터별 값으로 바꿨다 |
| 버전 | 책은 1.18, 여기는 1.20.5. 1.19부터 정책이 기본으로 로컬 클러스터만 고른다 |
| 설치 | 책은 helm, 여기는 `common/kind/up.sh`(cilium-cli)와 `cilium upgrade --reuse-values` |
| 인증서 생성 | 책은 cronJob, 여기는 차트 기본(helm). `authMode: cluster`는 책과 같다 |
| 05-patch-sever-cert.sh | 1.18.5 이전 버그용이라 넣지 않았다 |
| 시험 Pod | 책은 `kubectl run -it --rm`, 여기는 이름 있는 Pod와 `exec` |
| 메시 값의 `id` | 책 스크립트는 클러스터 항목에 `id`를 넣지만 차트가 읽지 않아 뺐다 |
| 이미지 | nginx-unprivileged, alpine, netshoot을 태그와 digest로 고정했다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| up, E1~E8, cleanup, down | NOT RUN |

정적 검사만 했다. 예상값은 블로그, 책, 차트에서 가져온 것이고 실행 결과가 아니다.
