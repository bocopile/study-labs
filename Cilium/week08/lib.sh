# 8주차 공통 함수. 각 스크립트가 source 한다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
source "$(dirname "${BASH_SOURCE[0]}")/guard.sh"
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

restart_cilium() {
  lab_kube -n kube-system rollout restart deployment/cilium-operator ds/cilium
  lab_kube -n kube-system rollout status deployment/cilium-operator --timeout=300s
  lab_kube -n kube-system rollout status ds/cilium --timeout=300s
  cilium status --wait
}

set_values() {
  local key="$1"; shift
  lab_change_helm "$key" cilium upgrade --version "$CILIUM_VERSION" --reuse-values "$@"
  restart_cilium
}

# 이 실습이 set_values 로 바꾼 값만 되돌린다(복구 기록이 있을 때만). 되돌린 뒤 agent 를 재시작해 반영한다
restore_values() {
  local dir
  dir="$(lab_state_dir)" || return
  [[ -f "$dir/helm-$1.json" ]] || return 0
  lab_restore_helm "$1" || return
  restart_cilium
}

# $1 노드 이름. 그 노드의 에이전트 파드
agent_on() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$1" -o name | head -1; }
dbg() { local node="$1"; shift; kubectl -n kube-system exec "$(agent_on "$node")" -c cilium-agent -- cilium-dbg "$@"; }
status_line() { dbg kind-worker status --verbose | grep -E "^\s*($1):" || echo "($1 줄 없음)"; }
node_ip() { docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "$1"; }

# 컨테이너는 소유 라벨(lab=cilium-w08)과 만들 때 적어 둔 전체 ID가 모두 맞을 때만 지운다.
# $1 이름, $2 docker create/run 이 출력한 ID
own_container() {
  local dir
  dir="$(lab_state_dir)" || return
  docker inspect --type container -f '{{.Id}}' "$2" >"$dir/container-$1.id"
}

rm_container() {
  local name="$1" dir rec id
  dir="$(lab_state_dir)" || return
  rec="$dir/container-$name.id"
  id="$(docker ps -aq --no-trunc --filter "name=^/$name$" --filter "label=lab=cilium-w08")" || return
  if [[ -z "$id" ]]; then
    rm -f "$rec"
    return 0
  fi
  if [[ -r "$rec" && "$(cat "$rec")" == "$id" ]]; then
    docker rm -f "$id" >/dev/null && rm -f "$rec"
  else
    echo "소유 기록(ID)이 맞지 않아 건너뜀: $name. 직접 확인한다" >&2
    return 1
  fi
}

# 같은 이름의 컨테이너가 이 실습의 것이 아니면 멈춘다. 이 실습의 것이면 지운다
require_name_free() {
  local name="$1"
  rm_container "$name" || die "컨테이너 $name 을 지울 수 없다"
  [[ -z "$(docker ps -aq --filter "name=^/$name$")" ]] || die "이름이 $name 인 다른 컨테이너가 있다. 이 실습의 것이 아니라 지우지 않는다"
}

restore_maglev_labels() {
  local key rc=0
  for key in kind-worker-maglev kind-worker2-maglev kind-worker3-bgp kind-worker4-bgp; do
    lab_restore_metadata "$key" || rc=1
  done
  return "$rc"
}
