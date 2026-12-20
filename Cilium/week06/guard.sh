# week06 공용 가드. common/lib.sh를 먼저 source한다(lib-week.sh가 둘 다 source한다).
#
# 환경 A: 단일 노드 k3s(cilium-lab 또는 같은 정의의 일회용 VM cilium-lab-w06)에 Cilium 1.20.5가 Helm으로 설치돼 있고 KPR이 켜진 상태.
# 환경 E: 설정을 바꾸는 실험(E9, E10, 06B-E2). 일회용 VM에서는 그대로 실행하고, 기본 cilium-lab에서는
#   LAB06_ALLOW_CLUSTER_CHANGE=yes 를 명시해야 한다. 복구가 실패하면 VM을 다시 만들어야 하기 때문이다.
# common/lib.sh의 require_context는 호스트 이름을 lima-cilium-lab으로 고정하므로 같은 검사를 일회용 VM 이름까지 넓혀 반복한다
# (공용 파일은 바꾸지 않았다).

LAB06_BASE_HOST=lima-cilium-lab
LAB06_ISOLATED_HOST=lima-cilium-lab-w06

_lab06_check_node() {
  local host="$1"
  [[ -z "${KUBECONFIG:-}" || "$KUBECONFIG" == "$LAB_KUBECONFIG" ]] ||
    die "KUBECONFIG는 $LAB_KUBECONFIG 이어야 한다"
  [[ -r "$LAB_KUBECONFIG" ]] || die "k3s kubeconfig를 읽을 수 없다"
  export KUBECONFIG="$LAB_KUBECONFIG"
  [[ "$(kubectl config current-context)" == "$LAB_KUBE_CONTEXT" ]] || die "예상 context는 default다"
  [[ "$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')" == https://127.0.0.1:6443 ]] ||
    die "k3s API가 로컬 주소에 있지 않다"
  lab_kube get nodes -o json | jq -e --arg node "$host" --arg version "$LAB_K3S_VERSION" '
    (.items | length) == 1 and (.items[0] |
      .metadata.name == $node and .metadata.labels["node-role.kubernetes.io/control-plane"] != null
      and .status.nodeInfo.architecture == "arm64" and .status.nodeInfo.kubeletVersion == $version)
  ' >/dev/null || die "예상 대상은 이 VM의 arm64 k3s 서버 노드 1대($LAB_K3S_VERSION)다"
}

# Cilium 버전과 KPR 값을 확인한다. LAB06_EXPECT_KPR: true(기본) | false | any(확인하지 않음)
_lab06_check_cilium() {
  local want="${LAB06_EXPECT_KPR:-true}" version kpr
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/install-cilium.sh로 설치한 VM이어야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
  [[ "$want" == any ]] && return 0
  kpr="$(lab_kube -n kube-system get configmap cilium-config -o jsonpath='{.data.kube-proxy-replacement}')" ||
    die "cilium-config를 읽지 못했다"
  [[ "$kpr" == "$want" ]] ||
    die "kube-proxy-replacement가 $want 이어야 한다(현재 '$kpr'). 이전 실험이 설정을 바꿨다면 week06/e9-kpr-off.sh --restore 를 먼저 한다"
}

require_env_a() {
  local host
  host="$(hostname -s)"
  case "$host" in
    "$LAB06_BASE_HOST"|"$LAB06_ISOLATED_HOST") ;;
    *) die "이 VM에서는 실행하지 않는다: $host (환경 A는 $LAB06_BASE_HOST 또는 $LAB06_ISOLATED_HOST)" ;;
  esac
  _lab06_check_node "$host"
  _lab06_check_cilium
}

require_env_e() {
  local host
  host="$(hostname -s)"
  require_env_a
  if [[ "$host" == "$LAB06_BASE_HOST" ]]; then
    [[ "${LAB06_ALLOW_CLUSTER_CHANGE:-}" == yes ]] ||
      die "이 실험은 클러스터 전역 설정이나 노드의 유일한 agent를 바꾼다. 일회용 VM $LAB06_ISOLATED_HOST 에서 실행하는 것을 권한다. 기본 cilium-lab에서 의도해서 실행하려면 LAB06_ALLOW_CLUSTER_CHANGE=yes 를 준다(week06/README.md 1절)"
    echo "주의: 기본 cilium-lab에서 설정 변경 실험을 실행한다. 복구가 실패하면 VM을 다시 만든다" >&2
  fi
}
