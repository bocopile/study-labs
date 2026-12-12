# 모든 실습 스크립트가 source 한다.
set -euo pipefail
LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env.sh
source "$LIB_DIR/env.sh"
source "$LIB_DIR/../evidence.sh"
source "$LIB_DIR/../ownership.sh"
source "$LIB_DIR/../settings.sh"
LAB_OWNER="cilium-$(basename "$(cd "$(dirname "$0")" && pwd -P)")"

die() { echo "중단: $*" >&2; exit 1; }
step() { printf '\n== %s\n' "$*"; }

# 실습은 cilium-book VM 안에서만 한다
require_vm() {
  [[ "$(hostname)" == lima-cilium-book ]] || die "cilium-book VM 안에서 실행한다 (limactl shell cilium-book)"
}

# 현재 kubectl context 가 이 실습의 kind 클러스터가 아니면 멈춘다
require_context() {
  require_vm
  local want="kind-${1:-$CLUSTER_NAME}" got
  got="$(kubectl config current-context 2>/dev/null || true)"
  [[ "$got" == "$want" ]] || die "context 가 $want 가 아니다 (현재: ${got:-없음})"
  LAB_KUBE_CONTEXT="$want"
}


# kind 노드의 현재 전체 Docker ID 집합. 이름이 재사용돼도 소유 판정은 달라진다.
kind_node_ids() {
  local nodes node id
  nodes="$(kind get nodes --name "$1")" || return
  [[ -n "$nodes" ]] || return 1
  while IFS= read -r node; do
    id="$(docker inspect --type container -f '{{.Id}}' "$node")" || return
    printf '%s
' "$id"
  done <<<"$nodes"
}

kind_state_dir() {
  local root="$HOME/.local/state/cilium-lab/kind"
  (umask 077; mkdir -p "$root") || return
  printf '%s
' "$root"
}

kind_owned() {
  local dir="$1" name="$2" current
  [[ -s "$dir/$name.nodes" ]] || return 1
  current="$(kind_node_ids "$name" | sort)" || return
  [[ -n "$current" && "$current" == "$(cat "$dir/$name.nodes")" ]]
}
