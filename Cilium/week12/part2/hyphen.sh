#!/usr/bin/env bash
# LAB-12B-E1. 하이픈 하나가 응답을 바꾸는가? (환경 A, 쓰기: CiliumNetworkPolicy w12-hyphen, test Pod의 라벨 하나. 선행: LAB-12-E1, E2 정책 없음)
# 이 스크립트가 비교하는 것은 서로 다른 두 Pod가 아니라 같은 test Pod에서 app.kubernetes.io/name=test 라벨을 뗀 상태와 붙인 상태다.
# 따라서 표의 '라벨 없는 Pod'는 test에서 라벨을 뗀 상태이고, 같은 네임스페이스의 다른 라벨 Pod, 다른 네임스페이스의 test 라벨 Pod,
# metrics-collector, 클러스터 밖은 이 스크립트에 대응이 없다(그 칸은 규칙 구조와 소스에서 읽은 판정이다. kind 확장 E9는 별도 Pod를 쓴다).
source "$(dirname "$0")/../lib-week.sh"
record "$0" "$@"
require_context
require_setup
owner="$(lab_kube get ns "$NS_LAB" -o jsonpath='{.metadata.labels.study-lab}')"
[[ "$owner" == cilium-w12 ]] || die "앞 글의 w12-lab 라벨이 없다"
policies="$(lab_kube -n "$NS_LAB" get cnp,networkpolicy -o name)"
cluster_policies="$(lab_kube get ccnp -o name)"
[[ -z "$policies$cluster_policies" ]] || die "이미 정책이 있다. E2 정책만 있으면 ../cleanup.sh --policy-only로 정리한다"
label="$(lab_kube -n "$NS_LAB" get pod test -o jsonpath='{.metadata.labels.app\.kubernetes\.io/name}')"
[[ -z "$label" ]] || die "test의 app.kubernetes.io/name 라벨이 이미 있다"

trap 'rc=$?; [[ $rc == 0 ]] || echo "중단됨(종료 $rc). 정책과 test 라벨이 남아 있을 수 있다: bash week12/part2/cleanup.sh" >&2' EXIT
failures=0
# $4는 2편 표에서 이 단계가 채우는 칸이다.
probe() {
  local desc="$1" expected_8080="$2" expected_9113="$3" cell="$4" port rc outcome want
  for port in 8080 9113; do
    rc=0
    probe_port "$port" 2 || rc=$?
    case "$rc" in
      0) outcome=응답 ;;
      10) outcome='실패(정책 drop 확인)' ;;
      *) outcome='미판정' ;;
    esac
    if [[ "$port" == 8080 ]]; then want="$expected_8080"; else want="$expected_9113"; fi
    if [[ "$rc" != "$want" ]]; then failures=$((failures + 1)); fi
    printf '%s %s %s [표 칸: %s]\n' "$desc" "$port" "$outcome" "$cell"
  done
}

apply_policy() {
  local lead
  if [[ "$1" == and ]]; then lead="      toPorts:"; else lead="    - toPorts:"; fi
  owned_apply -n "$NS_LAB" -f - <<EOF
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: w12-hyphen
spec:
  endpointSelector:
    matchLabels:
      app.kubernetes.io/name: webserver
  ingress:
    - fromEndpoints:
        - matchLabels:
            app.kubernetes.io/name: test
$lead
        - ports:
            - port: "8080"
              protocol: TCP
EOF
}

apply_policy and
sleep 10
probe "AND, 라벨 없음" 10 10 "라벨 없는 Pod(test에서 라벨을 뗀 상태) x 하이픈 없음"
apply_policy or
sleep 10
probe "OR, 라벨 없음" 0 10 "라벨 없는 Pod(test에서 라벨을 뗀 상태) x 하이픈 있음"
lab_change_metadata part2-test -n "$NS_LAB" pod test labels app.kubernetes.io/name test
sleep 15
probe "OR, test 라벨" 0 0 "test 라벨 Pod x 하이픈 있음"
apply_policy and
sleep 10
probe "AND, test 라벨" 0 10 "test 라벨 Pod x 하이픈 없음"
[[ "$failures" == 0 ]] || die "판정 불일치 $failures건. 정책과 Pod 라벨을 확인하고 정리한 뒤 다시 실행한다"
