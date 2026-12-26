# 5주차 kind 예제 (환경 B)

kind 전제, 미실행(NOT RUN). 블로그 E7, E9, E10, E11이 이 디렉터리의 스크립트를 부릅니다. E3~E6, E8의 kind 변형은 본문이 호출하지 않는 보존 코드입니다. 같은 번호의 k3s용 스크립트는 한 단계 위의 `week05/`에 있고 환경과 명령이 다릅니다(차이 표는 [week05/README.md](../README.md) 2절).

책 VM의 `Cilium/`에서 `common/kind/up.sh week05/extra`로 준비합니다. E3, E5, E6, E8에 필요한 kind 전용 Pod는 `kubectl apply -f week05/extra/manifests/pods.yaml`로 만들고 두 Pod가 Ready인지 확인합니다(`nodeName: kind-worker`). `week05/extra/e3-route.sh`부터 번호순으로 실행한 뒤 `common/kind/down.sh`로 책 클러스터를 정리합니다. E7과 E9는 Pod 없이 실행하고, E10과 E11은 아래 절의 Pod를 씁니다.

## 노드 사이 패킷 (E10, E11)

`pods-remote.sh`가 `pod-a`(kind-worker)와 `pod-c`(kind-worker2)를 만듭니다. 캡처는 VM의 `sudo`, `nsenter`, `tcpdump`를 씁니다. 두 실습 모두 미실행이고 `bash -n` 문법 검사만 했습니다.

```bash
# 터널 모드(VXLAN)
bash common/kind/up.sh week05/extra
bash week05/extra/pods-remote.sh
bash week05/extra/e10-vxlan.sh
bash common/kind/down.sh

# 네이티브 라우팅: 같은 kind 설정, 값 파일만 다르다
bash common/kind/up.sh week05/extra kind.yaml values-native.yaml
bash week05/extra/pods-remote.sh
bash week05/extra/e11-native.sh
bash common/kind/down.sh
```

| LAB ID | 확인할 것 | 틀리면 |
| --- | --- | --- |
| LAB-05-E10 | 같은 ping을 세 자리에서 잡아 안쪽 TTL(64, 64, 63), 바깥과 안쪽 프레임의 50바이트 차이, 경로 MTU를 넘긴 ping의 실패를 본다 | 1과 2가 비면 pod-a의 위치와 라우팅 모드를, 3만 비면 받는 노드의 `monitor --type drop`을 본다 |
| LAB-05-E11 | 상대 PodCIDR 경로의 다음 홉이 노드 IP이고 eth0에서 Pod IP가 그대로 보인다 | 경로가 `cilium_host`를 가리키면 네이티브 값으로 설치되지 않은 것이다 |

소유자 이름은 환경 A와 같은 `cilium-w05`입니다(`extra/lib.sh`의 `LAB_OWNER`, 매니페스트 라벨 `lab: cilium-w05`).
