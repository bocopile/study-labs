# 15주차 스크립트가 source 한다
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"

ensure_ns() { owned_namespace "$1"; }
delete_ns() { owned_delete namespace "$1"; }
# Hubble 링 버퍼는 노드별이다. 실습 파드는 kind-worker 에 두고 그 노드의 에이전트에서 읽는다
NODE=kind-worker
agent() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$NODE" -o jsonpath='{.items[0].metadata.name}'; }
agent_exec() { kubectl -n kube-system exec "$(agent)" -c cilium-agent -- "$@"; }
# 사용: run_pod <ns> <이름> <이미지> <라벨> [명령...]
run_pod() {
  local ns="$1" name="$2" image="$3" labels="$4"; shift 4
  if [[ -n "$(kubectl -n "$ns" get pod "$name" --ignore-not-found -o name)" ]]; then
    owned_require -n "$ns" pod "$name"
    return
  fi
  owned_run -n "$ns" "$name" --image="$image" --labels="$labels" \
    --overrides="{\"spec\":{\"nodeSelector\":{\"kubernetes.io/hostname\":\"$NODE\"}}}" ${1:+--command -- "$@"}
}
relay_on() {
  kubectl -n kube-system get deploy hubble-relay >/dev/null 2>&1 || lab_change_helm relay cilium hubble enable
  cilium status --wait
}
# Relay 로 port-forward 를 열고 hubble CLI 를 쓸 수 있게 한다(책 p307)
relay_forward() {
  cilium hubble port-forward >/dev/null 2>&1 &
  PF=$!
  trap 'kill "$PF" 2>/dev/null || true' EXIT
  for _ in $(seq 30); do hubble status >/dev/null 2>&1 && return 0; sleep 1; done
  die "Relay 에 붙지 못했다"
}
# Helm 값만 바꾼다. 같은 차트 버전이라 --reuse-values 를 쓴다
helm_set() {
  local key="$1"; shift
  lab_change_helm "$key" cilium upgrade --version "$CILIUM_VERSION" --reuse-values "$@"
  cilium status --wait
}
restart_agents() {
  kubectl -n kube-system rollout restart ds/cilium
  kubectl -n kube-system rollout status ds/cilium --timeout=300s
  cilium status --wait
}
