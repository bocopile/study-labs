# 5주차 kind 예제 (환경 B)

kind 전제, 미실행(NOT RUN). 블로그 E7과 E9가 이 디렉터리의 스크립트를 부릅니다. E3~E6, E8의 kind 변형은 본문이 호출하지 않는 보존 코드입니다. 같은 번호의 k3s용 스크립트는 한 단계 위의 `week05/`에 있고 환경과 명령이 다릅니다(차이 표는 [week05/README.md](../README.md) 2절).

책 VM의 `Cilium/`에서 `common/kind/up.sh week05/extra`로 준비합니다. E3, E5, E6, E8에 필요한 kind 전용 Pod는 `kubectl apply -f week05/extra/manifests/pods.yaml`로 만들고 두 Pod가 Ready인지 확인합니다(`nodeName: kind-worker`). `week05/extra/e3-route.sh`부터 번호순으로 실행한 뒤 `common/kind/down.sh`로 책 클러스터를 정리합니다. E7과 E9는 Pod 없이 실행합니다.

소유자 이름은 환경 A와 같은 `cilium-w05`입니다(`extra/lib.sh`의 `LAB_OWNER`, 매니페스트 라벨 `lab: cilium-w05`).
