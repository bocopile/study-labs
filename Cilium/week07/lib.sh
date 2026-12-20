# 7주차 공통 함수. 각 스크립트가 source 한다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
# common/kind/lib.sh는 소유자를 cilium-<폴더 이름>(cilium-week07)으로 정한다. 5주차와 같이 cilium-w<번호>로 통일한다
LAB_OWNER=cilium-w07
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
NS=w7
NETSHOOT="nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2"

source "$W/guard.sh"

blocked() { echo "BLOCKED: $*" >&2; exit 3; }

# $1 초, 나머지는 성공할 때까지 반복할 명령
wait_for() {
  local end=$((SECONDS + $1)); shift
  until "$@"; do
    (( SECONDS < end )) || return 1
    sleep 3
  done
}

# Helm 값을 합쳐 바꾸고 operator, agent 를 재시작한다
set_values() {
  cilium upgrade --version "$CILIUM_VERSION" --reuse-values "$@"
  kubectl -n kube-system rollout restart deployment/cilium-operator ds/cilium
  kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s
  kubectl -n kube-system rollout status ds/cilium --timeout=300s
  cilium status --wait
}

# kind 도커 네트워크(/16)의 끝쪽 /29 를 LB 풀로 쓴다. 다르면 POOL_CIDR 를 직접 준다
pool_cidr() {
  [[ -n "${POOL_CIDR:-}" ]] && { echo "$POOL_CIDR"; return; }
  local subnet
  subnet="$(docker network inspect kind -f '{{range .IPAM.Config}}{{println .Subnet}}{{end}}' | grep -v : | grep . | head -1)"
  [[ "$subnet" == *.0.0/16 ]] || blocked "kind 네트워크가 /16 이 아니다($subnet). POOL_CIDR 를 직접 지정한다"
  echo "${subnet%.0.0/16}.255.200/29"
}

ensure_pool() {
  local cidr
  cidr="$(pool_cidr)"
  owned_apply -f - <<YAML
apiVersion: cilium.io/v2
kind: CiliumLoadBalancerIPPool
metadata:
  name: lab-pool
  labels: {lab: cilium-w07}
spec:
  blocks:
    - cidr: "$cidr"
  serviceSelector:
    matchLabels:
      io.kubernetes.service.namespace: $NS
YAML
}

ensure_app() {
  owned_namespace "$NS"
  owned_apply -n "$NS" -f "$M/bookinfo.yaml"
  kubectl -n "$NS" wait --for=condition=Available deployment --all --timeout=300s
}

svc_ip() { kubectl -n "$NS" get svc "$1" -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true; }
has_svc_ip() { [[ -n "$(svc_ip "$1")" ]]; }

# 클러스터 밖(kind 네트워크의 별도 컨테이너)에서 요청한다. 상태 코드와 종료 코드를 함께 낸다
outside_curl() {
  local rc=0 code
  code="$(docker run --rm --network kind "$NETSHOOT" curl -m 5 -s -o /dev/null -w '%{http_code}' "$1")" || rc=$?
  echo "outside $1 -> code=$code exit=$rc"
}

programmed() {
  [[ "$(kubectl -n "$NS" get gateway "$1" -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' 2>/dev/null)" == True ]] \
    && [[ -n "$(gw_ip "$1")" ]]
}
gw_ip() { kubectl -n "$NS" get gateway "$1" -o jsonpath='{.status.addresses[0].value}' 2>/dev/null || true; }
