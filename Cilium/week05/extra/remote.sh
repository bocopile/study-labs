# E10, E11 이 lib.sh 다음에 source 한다. pod-c 는 두 번째 워커에 있다
REMOTE=kind-worker2

require_remote_pods() {
  kubectl wait --for=condition=Ready pod/pod-a pod/pod-c --timeout=120s || die "먼저 bash week05/extra/pods-remote.sh 를 실행한다"
  [[ "$(kubectl get pod pod-a -o jsonpath='{.spec.nodeName}')" == "$NODE" ]] || die "pod-a 가 $NODE 에 없다"
  [[ "$(kubectl get pod pod-c -o jsonpath='{.spec.nodeName}')" == "$REMOTE" ]] || die "pod-c 가 $REMOTE 에 없다"
}

ip_hex() { printf '0x%02x%02x%02x%02x' $(tr . ' ' <<<"$1"); }

# capture <노드> <장치> <필터> <저장 경로> [tcpdump 추가 인자...]: 요청과 응답 2개를 기다린다(최대 30초)
capture() {
  local node="$1" dev="$2" filter="$3" out="$4"; shift 4
  NODE="$node" in_node_netns timeout 30 tcpdump -lnnev "$@" -i "$dev" -c 2 "$filter" >"$out.out" 2>"$out.err" &
  wait_line "$out.err" 'listening on' || die "tcpdump 가 시작하지 않았다($node $dev): $(cat "$out.err")"
}
