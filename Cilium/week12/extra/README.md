# 12주차 책 확장 예제

kind 전제, 미실행. E8~E15는 별도의 `w12-book`과 `metrics` 네임스페이스 및 여러 노드를 사용하는 책 확장이다. E9와 E15에는 2편과 유사한 비교 외에 metrics 클라이언트와 ServiceAccount 시연이 포함돼 있다.

책 VM의 `Cilium/`에서 `common/kind/up.sh week12/extra`로 준비한다. `week12/extra/e8-book-from-endpoints.sh`부터 E15까지 번호순으로 실행한다. E12는 CoreDNS 정책을 잠시 적용하며 E13은 외부 연결을 전제로 한다. 마지막에 `common/kind/down.sh`로 실습 클러스터를 정리한다.
