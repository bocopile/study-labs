# week11 공용 가드. common/kind/lib.sh 다음에 source 한다(helpers.sh가 source 한다).
#
# 환경 B(다중 노드): cilium-book VM 안의 kind 클러스터 `kind`, 5노드(control-plane 1, 일반 워커 2, egress 워커 2),
#   Kubernetes v1.33.4, Cilium 차트 $CILIUM_VERSION. common/kind/up.sh week11 이 만든 것이어야 한다.
# 환경 D(외부 통신): kind Docker 네트워크에 붙인 echo 서버 컨테이너(cilium-echo, cilium-echo2), 캡처 컨테이너,
#   egress 노드 컨테이너 안의 보조 IP. 컨테이너는 라벨과 생성 때 적어 둔 컨테이너 ID가 모두 맞을 때만 지운다.
# 공용 파일(common/)은 바꾸지 않았다. require_context 의 검사에 이 주차의 검사를 더해 반복한다.

W11_NODES="kind-control-plane kind-worker kind-worker2 kind-worker3 kind-worker4"

# 인자 loose: 정리(cleanup.sh)용. 일부만 만들어진 상태에서도 정리할 수 있도록 라벨, Cilium 버전 검사는 건너뛴다.
require_week11() {
  local mode="${1:-strict}" dir want_kubelet nodes
  require_context
  dir="$(kind_state_dir)" || die "kind 상태 디렉터리를 만들지 못했다"
  kind_owned "$dir" "$CLUSTER_NAME" ||
    die "클러스터 $CLUSTER_NAME 이 common/kind/up.sh 가 만든 것이 아니거나 노드가 바뀌었다. 직접 만든 클러스터에는 실행하지 않는다"
  nodes="$(lab_kube get nodes -o json)" || die "노드 목록을 읽지 못했다"
  jq -e --arg want "$W11_NODES" '
    ([.items[].metadata.name] | sort) == ($want | split(" ") | sort)
  ' >/dev/null <<<"$nodes" || die "예상 노드는 $W11_NODES 5대다(week11/kind.yaml)"
  [[ "$mode" == loose ]] && return 0
  want_kubelet="${KIND_NODE_IMAGE#*:}"; want_kubelet="${want_kubelet%%@*}"
  jq -e --arg v "$want_kubelet" 'all(.items[]; .status.nodeInfo.kubeletVersion == $v)' >/dev/null <<<"$nodes" ||
    die "kubelet 버전이 $want_kubelet 이 아닌 노드가 있다"
  jq -e '
    [.items[] | select(.metadata.name == "kind-worker3" or .metadata.name == "kind-worker4")
      | .metadata.labels["egress-node"] == "true"] | length == 2 and all
  ' >/dev/null <<<"$nodes" || die "kind-worker3, kind-worker4 에 egress-node=true 라벨이 없다(week11/kind.yaml 로 만든 클러스터가 아니다)"
  [[ "$(lab_helm_state | jq -er .version)" == "$CILIUM_VERSION" ]] ||
    die "Cilium 차트가 $CILIUM_VERSION 이 아니다. common/kind/up.sh week11 로 만든 클러스터여야 한다"
}
