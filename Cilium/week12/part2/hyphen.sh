#!/usr/bin/env bash
# 하이픈 하나가 응답을 바꾸는가?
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

failures=0
probe() {
  local desc="$1" expected_8080="$2" expected_9113="$3" port rc outcome want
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
    printf '%s %s %s\n' "$desc" "$port" "$outcome"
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
probe "AND, 라벨 없음" 10 10
apply_policy or
sleep 10
probe "OR, 라벨 없음" 0 10
lab_change_metadata part2-test -n "$NS_LAB" pod test labels app.kubernetes.io/name test
sleep 15
probe "OR, test 라벨" 0 0
apply_policy and
sleep 10
probe "AND, test 라벨" 0 10
# [예상 - 미검증] AND, 라벨 없음: 8080 실패, 9113 실패
# [예상 - 미검증] OR, 라벨 없음: 8080 응답, 9113 실패
# [예상 - 미검증] OR, test 라벨: 8080 응답, 9113 응답
# [예상 - 미검증] AND, test 라벨: 8080 응답, 9113 실패
# 다르면: 반영이 늦었을 수 있으므로 probe를 한 번 더 실행하고, 그래도 다르면 kubectl get cnp,ccnp -A와 Pod 라벨을 본다
[[ "$failures" == 0 ]] || die "판정 불일치 $failures건. 정책과 Pod 라벨을 확인하고 정리한 뒤 다시 실행한다"
