# week15 공용 가드. lib-week.sh가 common/kind/lib.sh 뒤에 source한다.
#
# 환경 B(kind 3노드)이고 인터넷에 나가는 요청(example.com, 이미지 받기)이 있는 실습이다. 이 파일은 클러스터를 바꾸지 않고 읽기만 한다.
# common/kind/lib.sh의 require_context는 VM 이름과 context 이름만 본다. 여기서는 같은 검사를 생성 기록, 노드 이름,
# Cilium 차트 버전까지 넓힌다(공용 파일은 바꾸지 않았다). 선행 객체는 소유 표시(cilium-w15)까지 확인한다.

W15_NODES="kind-control-plane kind-worker kind-worker2"

# 클러스터가 common/kind/up.sh week15 로 만든 kind 3노드인지 본다(Helm을 읽지 못하는 상태의 정리에도 쓴다).
require_cluster() {
  local nodes want
  [[ "$CLUSTER_NAME" == kind ]] || die "CLUSTER_NAME 은 kind 이어야 한다(현재 $CLUSTER_NAME)"
  kind_owned "$(kind_state_dir)" "$CLUSTER_NAME" ||
    die "common/kind/up.sh week15 로 만든 클러스터가 아니다(생성 기록과 현재 노드 ID 불일치)"
  nodes="$(lab_kube get node -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | sort | paste -sd' ' -)" ||
    die "노드 목록을 읽지 못했다"
  want="$(tr ' ' '\n' <<<"$W15_NODES" | sort | paste -sd' ' -)"
  [[ "$nodes" == "$want" ]] || die "노드가 $W15_NODES 가 아니다(현재 $nodes)"
}

# require_context 에 require_cluster 와 Cilium 차트 버전 확인을 더한다.
require_env_b() {
  local version
  require_context
  require_cluster
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh week15 로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
}

# e4 가 만든 hubble-l7 네임스페이스와 client 파드가 이 실습의 것인지 소유 표시까지 확인한다(e5, e8 의 선행)
require_l7_client() {
  owned_require namespace hubble-l7 ||
    die "네임스페이스 hubble-l7 이 없거나 이 실습의 것이 아니다. 먼저 week15/e4-l7-stages.sh 를 실행한다"
  owned_require -n hubble-l7 pod client ||
    die "파드 hubble-l7/client 가 없거나 이 실습의 것이 아니다. 먼저 week15/e4-l7-stages.sh 를 실행한다"
}
