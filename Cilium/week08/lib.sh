# 8주차 공통 함수. 각 스크립트가 source 한다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
NETSHOOT="nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2"
FRR_IMAGE="quay.io/frrouting/frr:10.3.1@sha256:f90d26a9fd5c14fc5795a73b4254ac88bc3186c45bbeb220a225fb6182de812c"

blocked() { echo "BLOCKED: $*" >&2; exit 3; }

# kind 노드는 VM 커널을 함께 쓴다. 커널 버전과 설정을 먼저 확인한다
require_kernel() {
  local want="$1"; shift
  local cfg="/boot/config-$(uname -r)" opt
  [[ "$(printf '%s\n%s\n' "$want" "$(uname -r)" | sort -V | head -1)" == "$want" ]] || blocked "커널 $(uname -r) < $want"
  [[ -r "$cfg" ]] || blocked "$cfg 를 읽을 수 없어 커널 지원을 확인하지 못한다"
  for opt in "$@"; do
    grep -qE "^$opt=(y|m)" "$cfg" || blocked "커널 설정 $opt 가 없다"
    grep -E "^$opt=" "$cfg"
  done
}

wait_for() {
  local end=$((SECONDS + $1)); shift
  until "$@"; do
    (( SECONDS < end )) || return 1
    sleep 3
  done
}

set_values() {
  local key="$1"; shift
  lab_change_helm "$key" cilium upgrade --version "$CILIUM_VERSION" --reuse-values "$@"
  kubectl -n kube-system rollout restart deployment/cilium-operator ds/cilium
  kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s
  kubectl -n kube-system rollout status ds/cilium --timeout=300s
  cilium status --wait
}

# $1 노드 이름. 그 노드의 에이전트 파드
agent_on() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$1" -o name | head -1; }
dbg() { local node="$1"; shift; kubectl -n kube-system exec "$(agent_on "$node")" -c cilium-agent -- cilium-dbg "$@"; }
status_line() { dbg kind-worker status --verbose | grep -E "^\s*($1):" || echo "($1 줄 없음)"; }
node_ip() { docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "$1"; }

# 이 실습이 만든 컨테이너만 지운다
rm_container() {
  local ids
  ids="$(docker ps -aq --filter "name=^/$1$" --filter "label=lab=cilium-w08")" || return
  [[ -z "$ids" ]] || docker rm -f "$ids" >/dev/null
}

restore_maglev_labels() {
  local key rc=0
  for key in kind-worker-maglev kind-worker2-maglev kind-worker3-bgp kind-worker4-bgp; do
    lab_restore_metadata "$key" || rc=1
  done
  return "$rc"
}
