# week09 스크립트가 common/kind/lib.sh 다음에 source 한다.
# CLUSTERS 로 클러스터 수를 줄인다. 예: CLUSTERS="red green" week09/up.sh
CLUSTERS="${CLUSTERS:-red green blue}"
W09="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$W09/guard.sh"

# 클러스터 이름 집합, 현재 context(kind-red), 클러스터별 context·생성 기록·Cilium 이름을 확인한다(guard.sh).
# 다른 클러스터 명령은 context 를 바꾸지 않고 --context 로 지정한다.
require_mesh() {
  guard_names
  require_context red
  guard_clusters
}
k() { local c="$1"; shift; kubectl --context "kind-$c" "$@"; }
kn() { local c="$1"; shift; kubectl --context "kind-$c" -n kube-system "$@"; }

# $1 클러스터. 에이전트, operator, apiserver(있으면) 재시작과 완료 대기
restart_cilium() {
  kn "$1" rollout restart ds/cilium deployment/cilium-operator
  if kn "$1" get deployment clustermesh-apiserver >/dev/null 2>&1; then
    kn "$1" rollout restart deployment/clustermesh-apiserver
    kn "$1" rollout status deployment/clustermesh-apiserver --timeout=300s
  fi
  kn "$1" rollout status ds/cilium --timeout=300s
  kn "$1" rollout status deployment/cilium-operator --timeout=300s
  cilium --context "kind-$1" status --wait
}

has() { [[ " $CLUSTERS " == *" $1 "* ]]; }

# green 의 상대 클러스터. 2개(red green)로 줄이면 red 를 쓴다. OPOOL 은 그 풀의 백엔드 정규식
if has blue; then OTHER=blue; OPOOL='10\.3\.'; else OTHER=red; OPOOL='10\.1\.'; fi
