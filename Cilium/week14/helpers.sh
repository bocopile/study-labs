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

# 공유 로그용 요약. 공개키는 앞 6자만 남기고 endpoint 와 allowed-ips 는 개수만 낸다. 개인키 필드는 읽지 않는다.
# 입력은 peers 객체의 배열이다.
WG_PEER_JQ='sort_by(."public-key") | to_entries | map({peer: .key, "public-key": ((.value."public-key" // "")[0:6] + "…"), "allowed-ips-count": ((.value."allowed-ips" // []) | length), "last-handshake-time": .value."last-handshake-time", "transfer-tx": .value."transfer-tx", "transfer-rx": .value."transfer-rx"})'
# 입력은 interfaces 객체의 배열이다.
WG_IFACE_JQ='.[] | {name, "listen-port": ."listen-port", "peer-count": ."peer-count", "public-key": ((."public-key" // "")[0:6] + "…"), peers: ((.peers // []) | '"$WG_PEER_JQ"')}'
# 상태 줄의 Pubkey 값을 앞 6자만 남긴다. 줄 형식이 다르면 그대로 나가므로 공유 전에 직접 본다.
mask_pubkey() { sed -E 's/(Pubkey: ?[A-Za-z0-9+\/]{6})[A-Za-z0-9+\/=]*/\1…/'; }
