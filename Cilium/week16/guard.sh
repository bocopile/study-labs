# week16 공용 가드. lib-week.sh 가 common/kind/lib.sh 뒤에 source 한다. 이 파일은 클러스터를 바꾸지 않고 읽기만 한다.
#
# 환경 B(kind 3노드) 위의 환경 E(Cilium 버전을 바꾸는 독립 변경 실험)다. common/kind/lib.sh 의 require_context 는 VM 이름과
# context 이름만 본다. 여기서는 같은 검사를 생성 기록(노드 ID), 노드 이름, Cilium 차트 버전, 에이전트 이미지 버전까지 넓힌다
# (공용 파일은 바꾸지 않았다). 매니페스트가 노드 이름 kind-worker, kind-worker2 를 고정하므로 CLUSTER_NAME 이 kind 가 아니면 거부한다.

W16_NODES="kind-control-plane kind-worker kind-worker2"

# 클러스터가 common/kind/up.sh week16 으로 만든 kind 3노드인지 본다(Helm 을 읽지 못하는 상태의 정리에도 쓴다).
require_cluster() {
  local nodes want
  [[ "$CLUSTER_NAME" == kind ]] || die "CLUSTER_NAME 은 kind 이어야 한다(현재 $CLUSTER_NAME)"
  kind_owned "$(kind_state_dir)" "$CLUSTER_NAME" ||
    die "common/kind/up.sh week16 으로 만든 클러스터가 아니다(생성 기록과 현재 노드 ID 불일치)"
  nodes="$(lab_kube get node -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | sort | paste -sd' ' -)" ||
    die "노드 목록을 읽지 못했다"
  want="$(tr ' ' '\n' <<<"$W16_NODES" | sort | paste -sd' ' -)"
  [[ "$nodes" == "$want" ]] || die "노드가 $W16_NODES 가 아니다(현재 $nodes)"
}

# require_context + require_cluster + 설치된 Cilium 차트가 인자로 준 버전 중 하나인지, 에이전트 이미지가 그 차트와 같은지.
# 사용: require_env_b "$FROM_VERSION" "$TO_VERSION"
require_env_b() {
  local version want ok=0
  require_context
  require_cluster
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh week16 으로 설치한 클러스터여야 한다"
  for want in "$@"; do [[ "$version" == "$want" ]] && ok=1; done
  (( ok )) || die "Cilium 차트가 $* 중 하나가 아니다(현재 $version). 버전을 맞추는 방법은 week16/README.md 의 순서를 본다"
  [[ "$(agent_version)" == "$version" ]] ||
    die "에이전트 이미지 $(agent_version) 와 차트 $version 이 다르다. 롤아웃이 끝나지 않았다. cilium status --wait 로 기다린다"
}
