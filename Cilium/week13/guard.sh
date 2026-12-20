# week13 공용 가드. lib-week.sh가 common/kind/lib.sh 다음에 source한다.
#
# 환경 B(kind 노드 3대)이고, 클러스터 밖 통신(환경 D)이 필요한 실습이 있다. 이 파일은 클러스터를 바꾸지 않고 읽기만 한다.
# common/kind/lib.sh의 require_context가 cilium-book VM 안과 context kind-kind를 확인한다. 여기서는 그 위에
# 노드 수, Cilium 차트 버전, L7 프록시, TLS Secret 방식, 선행 객체의 소유 표시(cilium-w13)를 더 확인한다.
# 소유 표시는 common/ownership.sh의 owned_require가 읽는 주석 study-labs.dev/owner 이다.
# 13주차 values.yaml은 kube-proxy를 남기므로 7주차와 달리 kube-proxy-replacement는 확인하지 않는다.

# 노드 3대와 차트 버전. E1(L7 프록시 설정을 직접 읽는 실습)은 이것만 부른다.
require_env_b() {
  local nodes version
  require_context
  nodes="$(kubectl get nodes -o name | wc -l | tr -d ' ')"
  [[ "$nodes" == 3 ]] || die "kind 노드가 3대가 아니다(현재 $nodes대). common/kind/up.sh week13 으로 만든 클러스터인지 확인한다"
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh week13 으로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
}

# L7 규칙을 쓰는 실습(E2, E3, E4, E6, E7, E8)은 L7 프록시가 켜져 있어야 한다.
require_l7() {
  local l7
  require_env_b
  l7="$(kubectl -n kube-system get configmap cilium-config -o jsonpath='{.data.enable-l7-proxy}')" ||
    die "cilium-config를 읽지 못했다"
  [[ "$l7" == true ]] || die "enable-l7-proxy가 true가 아니다(현재 '$l7'). week13/e1-proxy.sh 로 설정을 먼저 본다"
}

# E7은 Secret을 cilium-secrets에 직접 두는 방식(tls.secretSync.enabled=false)이어야 한다. 값 파일이 정한 Helm 값으로 확인한다.
require_tls_direct() {
  require_l7
  lab_helm_state | jq -e '.values.tls.secretSync.enabled == false' >/dev/null ||
    die "Helm 값 tls.secretSync.enabled 가 false가 아니다. common/kind/up.sh week13 으로 만든 클러스터인지 확인한다"
}

# 소유 표시 없는 CiliumNetworkPolicy가 남아 있으면 멈춘다. owned_delete 는 표시 없는 객체를 건너뛰므로,
# 손 명령으로 만든 정책이 파드의 egress/ingress 를 바꾼 채 결과가 섞이는 것을 막는다.
require_no_foreign_cnp() {
  local left
  left="$(kubectl -n "$1" get cnp -o name 2>/dev/null | tr '\n' ' ' || true)"
  [[ -z "$left" ]] ||
    die "네임스페이스 $1 에 소유 표시 없는 CiliumNetworkPolicy가 남아 있다: $left. 손 명령으로 만든 것이면 kubectl -n $1 delete cnp <이름> 으로 직접 지운 뒤 다시 실행한다"
}

# E8 은 E6 이 만든 네임스페이스와 test 파드(소유 표시 있음)가 있어야 한다.
require_book_test_pod() {
  owned_require namespace "$NS_BOOK" ||
    die "네임스페이스 $NS_BOOK 가 없거나 이 실습의 것이 아니다. 먼저 week13/e6-book-http.sh 를 실행한다"
  owned_require -n "$NS_BOOK" pod test ||
    die "파드 test 가 없거나 이 실습의 것이 아니다. 먼저 week13/e6-book-http.sh 를 실행한다"
}

# 증적(VM 의 evidence 디렉터리)에 PEM 블록(인증서, 개인 키)이 있는지 파일 이름만 알린다. 내용은 출력하지 않는다.
# 이 실습은 Secret 값을 출력하지 않지만, 손으로 kubectl get secret -o yaml 을 실행하고 같은 로그에 남겼을 수 있다.
warn_secret_in_evidence() {
  local root hits
  root="$(evidence_dir 2>/dev/null)" || return 0
  hits="$(grep -lE -- '-----BEGIN [A-Z ]*(PRIVATE KEY|CERTIFICATE)-----' "$root"/week13-*.log 2>/dev/null || true)"
  [[ -z "$hits" ]] ||
    { echo "경고: 아래 증적에 PEM 블록(인증서 또는 키)이 있다. 공유하지 말고 지운다. 내용은 출력하지 않았다." >&2; echo "$hits" >&2; }
  return 0
}
