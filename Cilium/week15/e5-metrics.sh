#!/usr/bin/env bash
# LAB-15-E5 (쓰기: Helm 값 변경, 끝나면 되돌린다): 메트릭 라벨의 컨텍스트 순서. 선행: e4
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
keys() { kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'hubble-metrics-server|hubble-metrics:|hubble-dynamic-metrics-config-path'; }

step "메트릭 설정이 없어야 시작한다"
cilium upgrade --help | grep -E -- '--reuse-values|--set |--values'
keys && die "이미 Hubble 메트릭 설정이 있다. 실행하지 않는다"
kubectl -n hubble-l7 get pod client >/dev/null || die "e4 를 먼저 실행한다"

restore() {
  step "복구"
  lab_restore_helm metrics
  cilium status --wait
  keys && echo "FAIL: 메트릭 키가 남았다" || echo "메트릭 키 없음"
  docker exec "$NODE" ss -ltn | grep 9965 && echo "9965 리스너가 남음: kubectl -n kube-system rollout restart ds/cilium" || echo "9965 리스너 없음"
}
trap restore EXIT

step "정적 메트릭 켜기 (책 p320)"
helm_set metrics --set 'hubble.metrics.enabled={dns,drop,tcp,flow,icmp,httpV2:sourceContext=workload|pod-name|dns|ip;destinationContext=workload|pod-name|dns|ip}'
kubectl -n kube-system rollout status ds/cilium --timeout=300s
step "트래픽"
for _ in $(seq 10); do kubectl -n hubble-l7 exec client -- curl -s -o /dev/null -m 5 -w '%{http_code}\n' http://example.com && break; sleep 3; done
step "kind-worker 의 9965 (에이전트는 hostNetwork)"
out="$(docker exec "$NODE" curl -s localhost:9965/metrics)"
echo "$out" | grep -E '^hubble_(flows_processed_total|http_requests_total)'
# [예상 - 미검증] http_requests_total 의 destination=example.com, source 는 파드 이름(워크로드 없는 파드라는 가정). 틀리면: 응답 플로우 기준으로 뒤집혔는지, 평가 순서를 본다
echo "$out" | grep -q '^hubble_http_requests_total.*destination="example.com"' || echo "destination=example.com 인 시계열이 없다(FAIL 로 기록)"
