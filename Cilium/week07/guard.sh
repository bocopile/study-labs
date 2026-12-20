# week07 공용 가드. lib.sh가 common/kind/lib.sh 다음에 source한다.
#
# 환경 B(kind 노드 3대)이고, 클러스터 밖 통신(환경 D)이 필요한 실습이다. 이 파일은 클러스터를 바꾸지 않고 읽기만 한다.
# common/kind/lib.sh의 require_context가 cilium-book VM 안과 context kind-kind를 확인한다. 여기서는 그 위에
# 노드 수, Cilium 차트 버전, kube-proxy 대체, 선행 객체의 소유 표시(cilium-w07)를 더 확인한다.
# 소유 표시는 common/ownership.sh의 owned_require가 읽는 주석 study-labs.dev/owner 이다.

require_env_b() {
  local nodes version kpr
  require_context
  nodes="$(kubectl get nodes -o name | wc -l | tr -d ' ')"
  [[ "$nodes" == 3 ]] || die "kind 노드가 3대가 아니다(현재 $nodes대). common/kind/up.sh week07 으로 만든 클러스터인지 확인한다"
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh week07 으로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
  kpr="$(kubectl -n kube-system get configmap cilium-config -o jsonpath='{.data.kube-proxy-replacement}')" ||
    die "cilium-config를 읽지 못했다"
  [[ "$kpr" == true ]] || die "kube-proxy-replacement가 true가 아니다(현재 '$kpr')"
}

# 선행 실습이 만든 객체인지 소유 표시까지 확인한다. 같은 이름의 다른 객체는 건드리지 않는다.
require_lab_ns() {
  owned_require namespace "$NS" || die "네임스페이스 $NS 가 없거나 이 실습의 것이 아니다. 먼저 week07/e1-ingress.sh 를 실행한다"
}

require_ingress() {
  require_lab_ns
  owned_require -n "$NS" ingress basic-ingress || die "Ingress basic-ingress 가 없다. 먼저 week07/e1-ingress.sh 를 실행한다"
}

require_pool() {
  owned_require ciliumloadbalancerippool lab-pool || die "풀 lab-pool 이 없다. 먼저 week07/e3-pool.sh 를 실행한다"
}

require_gatewayclass() {
  [[ "$(kubectl get gatewayclass cilium -o jsonpath='{.status.conditions[?(@.type=="Accepted")].status}' 2>/dev/null)" == True ]] ||
    die "GatewayClass cilium 이 없거나 Accepted 가 아니다. 먼저 week07/e5-gateway-api.sh 를 실행한다"
}

require_gateway() {
  require_lab_ns
  require_gatewayclass
  owned_require -n "$NS" gateway my-gateway || die "Gateway my-gateway 가 없다. 먼저 week07/e6-gateway.sh 를 실행한다"
  [[ -n "$(gw_ip my-gateway)" ]] || die "Gateway my-gateway 에 주소가 없다. kubectl -n $NS describe gateway my-gateway 로 조건을 본다"
}
