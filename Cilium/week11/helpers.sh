# week11 스크립트가 common/kind/lib.sh 다음에 source 한다.
W11="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$W11/guard.sh"
# kind 네트워크에 붙이는 클러스터 밖 echo 서버. 책의 태그를 digest 로 고정했다(arm64 지원 확인)
ECHO_IMAGE="kicbase/echo-server:1.0@sha256:127ac38a2bb9537b7f252addff209ea6801edcac8a92c8b1104dacd66a583ed6"
NETSHOOT="nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2"
LABEL="cilium-lab=week11"

# 컨테이너 소유 기록: 만든 직후 전체 컨테이너 ID 를 상태 파일에 적는다. 정리는 라벨과 이 ID 가 모두 맞을 때만 한다.
container_record_file() { local dir; dir="$(lab_state_dir)" || return; printf '%s/container-%s.id\n' "$dir" "$1"; }
record_container() { # $1 이름 $2 전체 ID
  local f; f="$(container_record_file "$1")" || return
  (umask 077; printf '%s\n' "$2" >"$f")
}
# $1 이름. 라벨과 기록한 ID 가 모두 맞아야 통과한다
container_owned() {
  local f id
  f="$(container_record_file "$1")" || return 1
  [[ -s "$f" ]] || return 1
  id="$(docker inspect -f '{{.Id}}' "$1" 2>/dev/null)" || return 1
  [[ "$(docker inspect -f '{{index .Config.Labels "cilium-lab"}}' "$1")" == week11 && "$id" == "$(cat "$f")" ]]
}
# $1 이름. 소유가 맞는 컨테이너만 지우고 기록도 지운다
remove_container() {
  local f; f="$(container_record_file "$1")" || return
  if docker inspect "$1" >/dev/null 2>&1; then
    container_owned "$1" || { echo "건너뜀: 컨테이너 $1 의 라벨이나 생성 기록(ID)이 맞지 않는다. 직접 만든 것이면 직접 지운다" >&2; return 1; }
    docker rm -f "$1" >/dev/null
  fi
  rm -f "$f"
}
# $1 컨테이너 이름. 없으면 만든다(외부 서버 역할. 이미지를 외부 레지스트리에서 받는다)
ensure_echo() {
  if ! docker inspect "$1" >/dev/null 2>&1; then
    local id
    id="$(docker run -d --name "$1" --label "$LABEL" --network kind "$ECHO_IMAGE")" || return
    record_container "$1" "$(docker inspect -f '{{.Id}}' "$id")" || return
  fi
  container_owned "$1" || die "$1 소유권 불일치(라벨 또는 생성 기록). 같은 이름의 다른 컨테이너를 지우지 않는다"
  [[ "$(docker inspect -f '{{.State.Running}}' "$1")" == true ]] || docker start "$1" >/dev/null
}
# 선행 실습이 만든 컨테이너인지 확인한다
require_echo() { container_owned "$1" || die "$1 가 없거나 이 실습이 만든 컨테이너가 아니다. e4 를 먼저 한다"; }
ip_of() { docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "$1"; }
node_ip() { kubectl get node "$1" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}'; }
agent_on() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$1" -o name; }
masq_line() { kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep Masquerading; }
since() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# 인자를 cilium upgrade 에 넘기고 재시작 완료까지 기다린다
apply_cilium() {
  local key="$1"; shift
  lab_change_helm "$key" cilium upgrade --version "$CILIUM_VERSION" --reuse-values "$@"
  kubectl -n kube-system rollout restart ds/cilium deployment/cilium-operator
  kubectl -n kube-system rollout status ds/cilium --timeout=300s
  kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s
  cilium status --wait
}
ensure_client() {
  owned_apply -n default -f "$W11/manifests/client-pod.yaml"
  kubectl -n default wait --for=condition=Ready pod/client --timeout=120s
}

# 기존 주소를 덮어쓰지 않고 추가에 성공한 주소와 컨테이너 ID만 남긴다.
add_egress_ip() {
  local state id
  state="$(lab_state_dir)" || return
  state+="/ip-$1"
  id="$(docker inspect -f '{{.Id}}' "$1")"
  if [[ -f "$state" ]]; then
    [[ "$(cat "$state")" == "$id $2" ]] || die "기존 보조 IP 기록이 다르다: $state"
    docker exec "$id" ip -4 -o addr show dev eth0 | awk '{print $4}' | grep -Fxq "$2"
    return
  fi
  docker exec "$id" ip addr add "$2" dev eth0 || return
  (umask 077; printf '%s %s
' "$id" "$2" >"$state") ||
    { docker exec "$id" ip addr del "$2" dev eth0; return 1; }
}
restore_egress_ip() {
  local state id cidr addrs
  state="$(lab_state_dir)" || return
  state+="/ip-$1"
  [[ -f "$state" ]] || return 0
  read -r id cidr <"$state"
  [[ "$(docker inspect -f '{{.Id}}' "$1")" == "$id" ]] || die "보조 IP 대상 노드가 바뀌었다"
  addrs="$(docker exec "$id" ip -4 -o addr show dev eth0)" || return
  if awk '{print $4}' <<<"$addrs" | grep -Fxq "$cidr"; then
    docker exec "$id" ip addr del "$cidr" dev eth0 || return
  fi
  rm "$state"
}
