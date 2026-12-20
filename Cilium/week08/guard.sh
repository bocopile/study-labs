# 8주차 환경 가드(환경 B: cilium-book VM의 kind 5노드). lib.sh가 source 한다.
#
# 기대 환경: kind 노드 5대(control-plane 1, worker 4, 영역 zone-a 2대와 zone-b 2대, 노드 이미지 ${KIND_NODE_IMAGE}),
# kube-proxy 없음, Cilium ${CILIUM_VERSION} Helm 릴리스, native routing, KPR, BPF 마스커레이딩.
# 이 검사는 정적으로 작성했고 실행한 적이 없다(NOT RUN). 설정 키 이름은 cilium-config 의 키를 읽는 가정이다.
#
# 사용: require_env_b [mode]
#   base    기본. 값을 바꾸는 스크립트(e2~e4, x1~x3). 이전 실행의 복구 기록이 남아 있으면 멈춘다
#   read    읽기 전용(e1). 복구 기록은 확인하지 않는다
#   netkit  x4. datapath-mode 가 netkit 이어야 한다(새 클러스터 values-netkit.yaml)
#   cleanup cleanup.sh. 컨텍스트와 노드 수만 확인한다. 값이 바뀌어 있어도 정리는 해야 하기 때문이다

W08_WANT_NODES='["kind-control-plane","kind-worker","kind-worker2","kind-worker3","kind-worker4"]'

require_env_b() {
  local mode="${1:-base}" cfg dir f version
  require_context
  [[ "${CLUSTER_NAME}" == kind ]] || die "8주차는 kind 이름이 kind 인 클러스터를 쓴다(현재 CLUSTER_NAME=$CLUSTER_NAME)"

  lab_kube get nodes -o json | jq -e --argjson want "$W08_WANT_NODES" '
    ([.items[].metadata.name] | sort) == ($want | sort)' >/dev/null ||
    die "노드가 kind-control-plane 과 kind-worker, kind-worker2~4 다섯 대가 아니다. 8주차는 common/kind/up.sh week08 로 만든 클러스터에서 한다"
  [[ "$mode" == cleanup ]] && return 0

  lab_kube get nodes -o json | jq -e --arg ver "$KUBECTL_VERSION" '
    def zone($n): [.items[] | select(.metadata.name == $n)][0].metadata.labels["topology.kubernetes.io/zone"];
    (all(.items[]; .status.nodeInfo.architecture == "arm64" and .status.nodeInfo.kubeletVersion == $ver))
    and zone("kind-worker") == "zone-a" and zone("kind-worker2") == "zone-a"
    and zone("kind-worker3") == "zone-b" and zone("kind-worker4") == "zone-b"' >/dev/null ||
    die "노드의 아키텍처(arm64), kubelet 버전($KUBECTL_VERSION), 영역 라벨(worker, worker2는 zone-a, worker3, worker4는 zone-b)이 기대와 다르다"

  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh 로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"

  cfg="$(lab_kube -n kube-system get configmap cilium-config -o json | jq -c .data)" || die "cilium-config 를 읽지 못했다"
  [[ "$(jq -r '."routing-mode" // ""' <<<"$cfg")" == native ]] || die "routing-mode 가 native 가 아니다. 8주차는 native routing 이다"
  [[ "$(jq -r '."kube-proxy-replacement" // ""' <<<"$cfg")" == true ]] || die "kube-proxy-replacement 가 true 가 아니다"
  [[ "$(jq -r '."enable-bpf-masquerade" // ""' <<<"$cfg")" == true ]] || die "enable-bpf-masquerade 가 true 가 아니다. 이 실습은 BPF 마스커레이딩이 전제다"
  if [[ "$mode" == netkit ]]; then
    [[ "$(jq -r '."datapath-mode" // ""' <<<"$cfg")" == netkit ]] ||
      die "datapath-mode 가 netkit 이 아니다. common/kind/up.sh week08 kind.yaml values-netkit.yaml 로 새로 만든 클러스터에서 한다"
  else
    [[ "$(jq -r '."datapath-mode" // "veth"' <<<"$cfg")" != netkit ]] ||
      die "netkit 클러스터다. e1~e4, x1~x3 는 values.yaml 로 만든 클러스터에서 한다(common/kind/down.sh 후 common/kind/up.sh week08)"
  fi

  if [[ "$mode" == base || "$mode" == netkit ]]; then
    dir="$(lab_state_dir)" || die "상태 경로를 만들지 못했다"
    for f in "$dir"/helm-*.json "$dir"/meta-*.json "$dir"/container-*.id; do
      [[ -e "$f" ]] || continue
      die "이전 실행의 복구 기록이 남아 있다: $f. week08/cleanup.sh 를 먼저 실행한다"
    done
  fi
}
