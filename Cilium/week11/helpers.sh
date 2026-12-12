# week11 스크립트가 common/kind/lib.sh 다음에 source 한다.
W11="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# kind 네트워크에 붙이는 클러스터 밖 echo 서버. 책의 태그를 digest 로 고정했다(arm64 지원 확인)
ECHO_IMAGE="kicbase/echo-server:1.0@sha256:127ac38a2bb9537b7f252addff209ea6801edcac8a92c8b1104dacd66a583ed6"
NETSHOOT="nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2"
LABEL="cilium-lab=week11"

# $1 컨테이너 이름. 없으면 만든다
ensure_echo() {
  if ! docker inspect "$1" >/dev/null 2>&1; then
    docker run -d --name "$1" --label "$LABEL" --network kind "$ECHO_IMAGE" >/dev/null
  fi
  [[ "$(docker inspect -f '{{index .Config.Labels "cilium-lab"}}' "$1")" == week11 ]] ||
    die "$1 소유권 불일치"
  [[ "$(docker inspect -f '{{.State.Running}}' "$1")" == true ]] || docker start "$1" >/dev/null
}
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
