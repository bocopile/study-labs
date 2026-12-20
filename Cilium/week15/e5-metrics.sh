#!/usr/bin/env bash
# LAB-15-E5 (쓰기: Helm 값 변경, 끝나면 되돌린다): 메트릭 라벨의 컨텍스트 순서. 선행: e4
# 공유 로그 비식별화: 메트릭 줄의 IP 는 mask_text 로 가린다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b
require_l7_client
keys() { kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'hubble-metrics-server|hubble-metrics:|hubble-dynamic-metrics-config-path'; }

step "메트릭 설정이 없어야 시작한다"
cilium upgrade --help | grep -E -- '--reuse-values|--set |--values'
keys && die "이미 Hubble 메트릭 설정이 있다. 실행하지 않는다"

CHANGED=
restore() {
  [[ -n "$CHANGED" ]] || return 0
  step "복구"
  lab_restore_helm metrics || { echo "FAIL: 복구하지 못했다. week15/cleanup.sh 를 실행한다" >&2; return 1; }
  cilium status --wait
  keys && echo "FAIL: 메트릭 키가 남았다" || echo "메트릭 키 없음"
  docker exec "$NODE" ss -ltn | grep 9965 && echo "9965 리스너가 남음: kubectl -n kube-system rollout restart ds/cilium" || echo "9965 리스너 없음"
}
add_exit restore

step "정적 메트릭 켜기 (책 p320)"
CHANGED=1
helm_set metrics --set 'hubble.metrics.enabled={dns,drop,tcp,flow,icmp,httpV2:sourceContext=workload|pod-name|dns|ip;destinationContext=workload|pod-name|dns|ip}'
kubectl -n kube-system rollout status ds/cilium --timeout=300s
step "트래픽"
for _ in $(seq 10); do kubectl -n hubble-l7 exec client -- curl -s -o /dev/null -m 5 -w '%{http_code}\n' http://example.com && break; sleep 3; done
step "client 파드의 ownerReferences (비어 있으면 파드를 직접 만든 것. 워크로드 이름이 없을 것이라는 본문의 가정을 이 출력과 아래 source 값으로 닫는다)"
kubectl -n hubble-l7 get pod client -o jsonpath='{.metadata.ownerReferences}{"\n"}'
step "kind-worker 의 9965 (에이전트는 hostNetwork)"
out="$(docker exec "$NODE" curl -s localhost:9965/metrics)"
grep -E '^hubble_(flows_processed_total|http_requests_total)' <<<"$out" | mask_text
grep -q '^hubble_http_requests_total.*destination="example.com"' <<<"$out" || echo "destination=example.com 인 시계열이 없다(FAIL 로 기록)"
