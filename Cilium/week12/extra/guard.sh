# week12/extra 가드(환경 B, cilium-book VM의 kind 3노드). extra/lib-week.sh가 common/kind/lib.sh 다음에 source 한다.
#
# 읽기만 한다. common/kind/lib.sh의 require_context가 cilium-book VM 안과 context kind-kind를 확인하고,
# 여기서는 이 저장소의 up.sh가 만든 클러스터인지(생성 기록의 노드 ID), 노드 3대, Cilium 차트 버전, 선행 객체의 소유 표시(cilium-w12)를 더 본다.

require_book_env() {
  local nodes version state
  require_context
  state="$(kind_state_dir)"
  kind_owned "$state" "$CLUSTER_NAME" ||
    die "클러스터 $CLUSTER_NAME 의 생성 기록과 현재 노드 ID가 일치하지 않는다. common/kind/up.sh week12/extra 로 만든 클러스터인지 확인한다"
  nodes="$(kubectl get nodes -o name | wc -l | tr -d ' ')"
  [[ "$nodes" == 3 ]] || die "kind 노드가 3대가 아니다(현재 $nodes대). common/kind/up.sh week12/extra 로 만든 클러스터인지 확인한다"
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh week12/extra 로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
}

# e9~e15의 선행: e8이 만든 네임스페이스와 Pod가 이 실습의 것(소유 표시 cilium-w12)인지 확인한다.
require_book_base() {
  require_book_env
  owned_require namespace "$NS_BOOK" || die "네임스페이스 $NS_BOOK 가 없거나 이 실습의 것이 아니다. 먼저 week12/extra/e8-book-from-endpoints.sh 를 실행한다"
  owned_require namespace "$NS_METRICS" || die "네임스페이스 $NS_METRICS 가 없거나 이 실습의 것이 아니다. 먼저 week12/extra/e8-book-from-endpoints.sh 를 실행한다"
  owned_require -n "$NS_BOOK" pod test || die "Pod test 가 없다. 먼저 week12/extra/e8-book-from-endpoints.sh 를 실행한다"
  owned_require -n "$NS_BOOK" pod other || die "Pod other 가 없다. 먼저 week12/extra/e8-book-from-endpoints.sh 를 실행한다"
  owned_require -n "$NS_METRICS" pod collector || die "Pod collector 가 없다. 먼저 week12/extra/e8-book-from-endpoints.sh 를 실행한다"
}

# 증적 로그는 record가 출력을 그대로 저장한다. 공유 전 week12/redact.sh 로 가린다(안쪽 실행에서만 찍힌다).
evidence_notice() {
  [[ -n "${LAB_RECORDING:-}" ]] || return 0
  echo "# 주의: 이 로그에는 Pod IP, 노드 이름, Hubble 이벤트가 그대로 들어간다. 공유 전 week12/redact.sh 로 가리고 직접 훑어 본다" >&2
}
