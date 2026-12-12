# 5주차 스크립트가 source 한다. "호스트"는 파드 둘이 있는 kind-worker 노드의 네트워크 네임스페이스다
source "$(dirname "${BASH_SOURCE[0]}")/../../common/kind/lib.sh"
LAB_OWNER=cilium-week05
M="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/manifests"
NODE=kind-worker

onnode() { docker exec "$NODE" "$@"; }
# kind 노드에는 tcpdump 가 없어 VM 의 도구를 노드 네임스페이스에서 실행한다
in_node_netns() { sudo nsenter -t "$(docker inspect -f '{{.State.Pid}}' "$NODE")" -n "$@"; }
agent_pod() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$NODE" -o name; }
agent() { kubectl -n kube-system exec "$(agent_pod)" -c cilium-agent -- "$@"; }
pod_ip() { kubectl get pod "$1" -o jsonpath='{.status.podIP}'; }
# 파드 eth0 의 짝인 노드 쪽 장치 이름
host_if() {
  local idx
  idx="$(kubectl exec "$1" -- cat /sys/class/net/eth0/iflink)"
  onnode ip -o link show | awk -F': ' -v i="$idx" '$1==i {print $2}' | cut -d@ -f1
}
require_pods() {
  kubectl wait --for=condition=Ready pod/pod-a pod/pod-b --timeout=60s || die "extra README의 kind Pod 준비를 먼저 한다"
}
# 파일에 문자열이 나올 때까지 최대 15초 기다린다
wait_line() {
  local _
  for _ in $(seq 30); do grep -q "$2" "$1" 2>/dev/null && return 0; sleep 0.5; done
  return 1
}
