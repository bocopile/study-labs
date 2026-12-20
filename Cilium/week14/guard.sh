# week14 공용 가드. lib.sh가 helpers.sh 다음에 source한다.
#
# 환경 B(kind 노드 3대, native routing, kube-proxy 대체)다. 이 파일은 클러스터를 바꾸지 않고 읽기만 한다.
# common/kind/lib.sh의 require_context가 cilium-book VM 안과 context kind-kind를 확인한다. 여기서는 그 위에
# 클러스터 이름, 노드 수와 이름, Cilium 차트 버전, kube-proxy 대체, 라우팅 모드를 더 확인한다.
# 매니페스트의 nodeName(kind-worker, kind-worker2)과 values.yaml의 k8sServiceHost(kind-control-plane)가
# 클러스터 이름 kind 를 전제로 하므로 CLUSTER_NAME 이 다르면 거부한다.

require_env_b() {
  local nodes version kpr routing n
  require_context
  [[ "$CLUSTER_NAME" == kind ]] ||
    die "CLUSTER_NAME 이 kind 가 아니다(현재 $CLUSTER_NAME). 매니페스트가 노드 이름 kind-worker, kind-worker2 를 고정한다"
  nodes="$(kubectl get nodes -o name | wc -l | tr -d ' ')"
  [[ "$nodes" == 3 ]] || die "kind 노드가 3대가 아니다(현재 $nodes대). common/kind/up.sh week14 로 만든 클러스터인지 확인한다"
  for n in "$NODE1" "$NODE2"; do
    kubectl get node "$n" >/dev/null 2>&1 || die "노드 $n 이 없다. common/kind/up.sh week14 로 만든 클러스터인지 확인한다"
  done
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh week14 로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
  kpr="$(kubectl -n kube-system get configmap cilium-config -o jsonpath='{.data.kube-proxy-replacement}')" ||
    die "cilium-config를 읽지 못했다"
  [[ "$kpr" == true ]] || die "kube-proxy-replacement가 true가 아니다(현재 '$kpr')"
  routing="$(kubectl -n kube-system get configmap cilium-config -o jsonpath='{.data.routing-mode}')" ||
    die "cilium-config를 읽지 못했다"
  [[ "$routing" == native ]] || die "routing-mode가 native가 아니다(현재 '$routing'). 이 주차는 native routing 만 다룬다"
}

# e3: 암호화가 켜져 있어야 한다. e4: 꺼져 있어야 한다(켜져 있으면 양성 대조군이 성립하지 않는다)
require_wg_on() { wg_on || die "암호화가 꺼져 있다. 먼저 week14/e2-enable.sh 를 실행한다"; }
require_wg_off() { ! wg_on || die "암호화가 이미 켜져 있다. 양성 대조군이 성립하지 않는다(week14/cleanup.sh)"; }

# e4 가 만드는 Pod 가 이미 있으면 소유 표시와 상관없이 멈춘다(같은 이름의 객체를 덮어쓰지 않는다)
require_no_lab_pods() {
  local p
  for p in "$@"; do
    ! kubectl get pod "$p" >/dev/null 2>&1 || die "Pod $p 가 이미 있다. 이 실습의 것이면 week14/cleanup.sh 로 지운다"
  done
}
