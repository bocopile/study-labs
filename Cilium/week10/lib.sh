# 10주차 공통 함수. 각 스크립트가 source 한다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
source "$(dirname "${BASH_SOURCE[0]}")/guard.sh"
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
NETSHOOT="nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2"
FRR_IMAGE="quay.io/frrouting/frr:10.3.1@sha256:f90d26a9fd5c14fc5795a73b4254ac88bc3186c45bbeb220a225fb6182de812c"
BGP_POOL_CIDR="${BGP_POOL_CIDR:-192.168.200.0/29}"   # kind 서브넷 밖: BGP 경로가 있어야 닿는다

blocked() { echo "BLOCKED: $*" >&2; exit 3; }

wait_for() {
  local end=$((SECONDS + $1)); shift
  until "$@"; do
    (( SECONDS < end )) || return 1
    sleep 3
  done
}

set_values() {
  local key="$1"; shift
  lab_change_helm "$key" cilium upgrade --version "$CILIUM_VERSION" --reuse-values "$@"
  kubectl -n kube-system rollout restart deployment/cilium-operator ds/cilium
  kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s
  kubectl -n kube-system rollout status ds/cilium --timeout=300s
  cilium status --wait
}

# L2 풀은 kind 도커 네트워크(/16)의 끝쪽 /29. 다르면 POOL_CIDR 를 직접 준다
l2_pool_cidr() {
  [[ -n "${POOL_CIDR:-}" ]] && { echo "$POOL_CIDR"; return; }
  local subnet
  subnet="$(docker network inspect kind -f '{{range .IPAM.Config}}{{println .Subnet}}{{end}}' | grep -v : | grep . | head -1)"
  [[ "$subnet" == *.0.0/16 ]] || blocked "kind 네트워크가 /16 이 아니다($subnet). POOL_CIDR 를 직접 지정한다"
  echo "${subnet%.0.0/16}.255.200/29"
}

# $1 이름, $2 CIDR, $3 announcement 라벨 값
apply_pool() {
  owned_apply -f - <<YAML
apiVersion: cilium.io/v2
kind: CiliumLoadBalancerIPPool
metadata:
  name: $1
  labels: {lab: cilium-w10}
spec:
  blocks:
    - cidr: "$2"
  serviceSelector:
    matchLabels: {announcement: $3}
YAML
}

svc_ip() { kubectl -n default get svc "$1" -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true; }
has_svc_ip() { [[ -n "$(svc_ip "$1")" ]]; }
node_ip() { docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "$1"; }
agent_on() { kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$1" -o name | head -1; }

lease_holder() {
  kubectl -n kube-system get lease -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.holderIdentity}{"\n"}{end}' \
    | awk '/^cilium-l2announce-default[-.]httpd /{print $2}'
}

# 같은 L2(kind 네트워크)의 클라이언트 컨테이너. 없으면 만들고 ID를 기록한다
ensure_client() {
  local id
  if docker inspect --type container w10-client >/dev/null 2>&1; then
    container_owned w10-client || die "w10-client 가 이 실습의 컨테이너가 아니다(소유 라벨 또는 기록된 ID 불일치). 직접 확인한다"
    [[ "$(docker inspect -f '{{.State.Running}}' w10-client)" == true ]] || die "w10-client 가 실행 중이 아니다. cleanup.sh 후 e3 를 다시 한다"
    return
  fi
  id="$(docker run -d --name w10-client --label lab=cilium-w10 --network kind --cap-add NET_ADMIN --cap-add NET_RAW \
    "$NETSHOOT" sleep infinity)" || die "w10-client 를 만들지 못했다"
  record_container w10-client "$id"
}
client_curl() {
  local rc=0 code
  code="$(docker exec w10-client curl -m 5 -s -o /dev/null -w '%{http_code}' "$1")" || rc=$?
  echo "client $1 -> code=$code exit=$rc"
}
