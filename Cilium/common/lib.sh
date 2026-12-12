# 단일 노드 k3s 실습에서 source한다.
set -euo pipefail
LAB_COMMON="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CILIUM_VERSION=1.20.5
LAB_K3S_VERSION=v1.36.7+k3s1
LAB_KUBECONFIG=/etc/rancher/k3s/k3s.yaml
LAB_KUBE_CONTEXT=default

source "$LAB_COMMON/evidence.sh"
source "$LAB_COMMON/ownership.sh"
source "$LAB_COMMON/settings.sh"

die() { echo "중단: $*" >&2; exit 1; }

require_vm() {
  [[ "$(hostname -s)" == lima-cilium-lab ]] || die "cilium-lab VM 안에서 실행한다"
  [[ -z "${KUBECONFIG:-}" || "$KUBECONFIG" == "$LAB_KUBECONFIG" ]] ||
    die "KUBECONFIG는 $LAB_KUBECONFIG 이어야 한다"
  [[ -r "$LAB_KUBECONFIG" ]] || die "k3s kubeconfig를 읽을 수 없다"
  export KUBECONFIG="$LAB_KUBECONFIG"
  [[ "$(kubectl config current-context)" == "$LAB_KUBE_CONTEXT" ]] || die "예상 context는 default다"
  [[ "$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')" == https://127.0.0.1:6443 ]] ||
    die "k3s API가 로컬 주소에 있지 않다"
}

# CNI 설치 전에도 대상 식별은 가능해야 하므로 Ready는 doctor에서 확인한다.
require_context() {
  require_vm
  lab_kube get nodes -o json | jq -e --arg node "$(hostname -s)" --arg version "$LAB_K3S_VERSION" '
    (.items | length) == 1 and (.items[0] |
      .metadata.name == $node and .metadata.labels["node-role.kubernetes.io/control-plane"] != null
      and .status.nodeInfo.architecture == "arm64" and .status.nodeInfo.kubeletVersion == $version)
  ' >/dev/null || die "예상 대상은 이 VM의 arm64 k3s 서버 노드 1대($LAB_K3S_VERSION)다"
}
