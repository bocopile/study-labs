# week09 가드. common/kind/lib.sh 다음에 source 한다(helpers.sh 가 source 한다).
#
# 이 주차는 kind 클러스터 둘 이상(red, green, blue)을 다룬다. 현재 context 에만 기대면 다른 클러스터에
# 쓸 수 있으므로 이름, 순서, context, 생성 기록을 명시적으로 확인한다. 읽기만 한다.

W09_ALLOWED_SETS=("red green" "red green blue")

# 정적 검사(클러스터에 접근하지 않는다). CLUSTERS 는 "red green" 또는 "red green blue" 여야 한다.
# e3 가 첫 항목과 마지막 항목을 쓰고 e6 이 red 를 에이전트로 쓰므로 순서도 고정한다.
guard_names() {
  local s
  for s in "${W09_ALLOWED_SETS[@]}"; do
    [[ "$CLUSTERS" == "$s" ]] && return 0
  done
  die "CLUSTERS 는 'red green' 또는 'red green blue' 여야 한다(현재: '$CLUSTERS')"
}

# 클러스터마다 context, kind 클러스터, 생성 기록(노드 Docker ID), 노드 이름, Cilium 클러스터 이름을 확인한다.
guard_clusters() {
  local c state name
  state="$(kind_state_dir)"
  for c in $CLUSTERS; do
    kubectl config get-contexts -o name | grep -qx "kind-$c" || die "kubeconfig 에 context kind-$c 가 없다 (week09/up.sh)"
    kind get clusters 2>/dev/null | grep -qx "$c" || die "kind 클러스터 $c 가 없다 (week09/up.sh)"
    kind_owned "$state" "$c" || die "$c 의 생성 기록과 현재 노드 ID가 일치하지 않는다. 이 실습이 만든 클러스터가 아닐 수 있다"
    kubectl --context "kind-$c" get node "$c-control-plane" -o name >/dev/null ||
      die "context kind-$c 의 노드에 $c-control-plane 이 없다. 다른 클러스터를 가리킬 수 있다"
    name="$(kubectl --context "kind-$c" -n kube-system get configmap cilium-config -o jsonpath='{.data.cluster-name}')" ||
      die "kind-$c 의 cilium-config 를 읽지 못했다"
    [[ "$name" == "$c" ]] || die "kind-$c 의 Cilium cluster-name 이 $c 가 아니다(현재: '$name')"
  done
}
