#!/usr/bin/env bash
# LAB-11-E8 (쓰기: Bandwidth Manager, Pod 2개. 끝에 되돌린다): 어노테이션 뒤 처리량이 설정값 근처인가?
# 선행: common/kind/up.sh week11. 책 p238 은 kind 에서 동작하지 않는다고 쓴다. 꺼져 있으면 BLOCKED 로 끝난다(exit 3).
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

restore() {
  owned_delete -f "$W11/manifests/bw-pods.yaml"
  step "복구"
  lab_restore_helm bandwidth
}
trap restore EXIT

step "바꾸기 전 Helm 값 (복구 기준)"
helm -n kube-system get values cilium -o yaml

step "Bandwidth Manager 켜기"
apply_cilium bandwidth --set bandwidthManager.enabled=true
line="$(kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep BandwidthManager || true)"
echo "$line"
if [[ "$line" != *EDT* ]]; then
  kubectl -n kube-system logs ds/cilium -c cilium-agent | grep -i bandwidth || true
  echo "BLOCKED: 이 환경에서 Bandwidth Manager 가 켜지지 않았다"
  exit 3
fi
# [예상 - 미검증] 책대로면 BLOCKED. 블로그의 EDT 형식 예상은 VM 노드 기준이다. 틀리면(EDT 가 나오면) 아래를 그대로 측정한다

step "Pod 두 개 (서로 다른 노드)"
owned_apply -f "$W11/manifests/bw-pods.yaml"
kubectl -n default wait --for=condition=Ready pod/bw-server pod/bw-client --timeout=120s
srv="$(kubectl get pod bw-server -o jsonpath='{.status.podIP}')"
cli="$(kubectl get pod bw-client -o jsonpath='{.status.podIP}')"
agent="$(agent_on kind-worker2)"

step "어노테이션 전"
kubectl exec bw-client -- iperf3 -c "$srv" -t 10
step "어노테이션 뒤"
kubectl annotate pod bw-client kubernetes.io/egress-bandwidth="10M" --overwrite
for _ in $(seq 30); do
  kubectl -n kube-system exec "$agent" -c cilium-agent -- cilium-dbg bpf bandwidth list | grep -q 10M && break
  sleep 2
done
kubectl -n kube-system exec "$agent" -c cilium-agent -- cilium-dbg endpoint list | grep "$cli" || true
kubectl -n kube-system exec "$agent" -c cilium-agent -- cilium-dbg bpf bandwidth list
kubectl exec bw-client -- iperf3 -c "$srv" -t 10
# [예상 - 미검증] 두 번째가 10 Mbit/s 부근. 근거: 책 p240, 문서. 첫 측정이 10M 이하면 판정 보류
