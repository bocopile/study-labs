# 15주차 스크립트가 source 한다
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
# common/kind/lib.sh는 소유자를 cilium-<폴더 이름>(cilium-week15)으로 정한다. 5주차 이후와 같이 cilium-w<번호>로 통일한다
LAB_OWNER=cilium-w15
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"

source "$W/mask.sh"
source "$W/guard.sh"

# 종료 때 거꾸로 부를 정리 함수 목록. 스크립트가 중간에 멈춰도 port-forward 를 닫고 바꾼 값을 되돌린다
EXIT_FUNCS=()
add_exit() { EXIT_FUNCS+=("$1"); }
_run_exit() {
  local rc=$? i
  trap - EXIT
  for ((i = ${#EXIT_FUNCS[@]} - 1; i >= 0; i--)); do "${EXIT_FUNCS[i]}" || rc=1; done
  exit "$rc"
}
trap _run_exit EXIT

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
# 이 스크립트가 연 port-forward 만 닫는다(PF 와 그 자식 프로세스)
stop_forward() {
  local kids
  [[ -n "${PF:-}" ]] || return 0
  kids="$(pgrep -P "$PF" || true)"
  kill "$PF" $kids 2>/dev/null || true
}
# Relay 로 port-forward 를 열고 hubble CLI 를 쓸 수 있게 한다(책 p307). 종료 때 닫는다
relay_forward() {
  cilium hubble port-forward >/dev/null 2>&1 &
  PF=$!
  add_exit stop_forward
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
