# 5주차 기존 kind 예제

kind 전제, 미실행. 블로그 E3~E9에 대응하는 기존 구현을 이곳에 보존한다. k3s 파일럿은 E1과 E2만 포함한다.

책 VM의 `Cilium/`에서 `common/kind/up.sh week05/extra`로 준비한다. E3, E5, E6, E8에 필요한 kind 전용 Pod는 `kubectl apply -f week05/extra/manifests/pods.yaml`로 만들고 두 Pod가 Ready인지 확인한다. `week05/extra/e3-route.sh`부터 번호순으로 실행한 뒤 `common/kind/down.sh`로 책 클러스터를 정리한다.
