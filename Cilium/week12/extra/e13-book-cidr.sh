#!/usr/bin/env bash
# LAB-12-E13 (환경 B, 쓰기, 책 p263~264): toCIDR, 그리고 CIDR 은 Pod IP 에 적용되지 않는다. 선행: e8. 외부 접속 필요
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_book_base
owned_delete -n "$NS_BOOK" cnp
ip="$(kubectl -n "$NS_BOOK" get pod -l app.kubernetes.io/name=webserver -o jsonpath='{.items[0].status.podIP}')"

step "정책 전 (외부에 닿지 않으면 뒤 표를 읽지 않는다)"
expect allow "test -> 1.1.1.1" http "$NS_BOOK" test https://1.1.1.1
expect allow "test -> 1.0.0.1" http "$NS_BOOK" test https://1.0.0.1
[[ $TABLE_FAIL -eq 0 ]] || die "외부 접속이 안 된다"

step "toCIDR 1.1.1.1/32"
owned_apply -n "$NS_BOOK" -f "$M/tocidr.yaml"
expect deny  "test -> 1.0.0.1" http "$NS_BOOK" test https://1.0.0.1
expect allow "test -> 1.1.1.1" http "$NS_BOOK" test https://1.1.1.1

step "Pod 대역을 toCIDR 로 허용해도 Pod 에는 닿지 않는다"
owned_apply -n "$NS_BOOK" -f - <<YAML
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: client
spec:
  endpointSelector:
    matchLabels:
      app.kubernetes.io/name: test
  egress:
    - toCIDR:
        - "$ip/32"
YAML
expect deny "test -> webserver Pod IP (toCIDR)" http "$NS_BOOK" test "http://$ip:8080/"
owned_delete -n "$NS_BOOK" cnp
verdict
