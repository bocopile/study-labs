# week14 스크립트가 common/kind/lib.sh 다음에 source 한다.
W14="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NETSHOOT="nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2"
NODE1="${CLUSTER_NAME}-worker"    # 서버
NODE2="${CLUSTER_NAME}-worker2"   # 클라이언트

agent_on() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$1" -o name; }
wg_on() { [[ "$(kubectl -n kube-system get configmap cilium-config -o jsonpath='{.data.enable-wireguard}')" == true ]]; }

# $1 true|false. 값을 바꾸고 에이전트와 operator 를 재시작해 완료를 기다린다
set_wireguard() {
  lab_change_helm wireguard cilium upgrade --version "$CILIUM_VERSION" --reuse-values --set "encryption.enabled=$1" --set encryption.type=wireguard &&
    kubectl -n kube-system rollout restart ds/cilium deployment/cilium-operator &&
    kubectl -n kube-system rollout status ds/cilium --timeout=300s &&
    kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s &&
    cilium status --wait
}
