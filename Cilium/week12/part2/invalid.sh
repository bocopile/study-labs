#!/usr/bin/env bash
# 무효한 조합은 `VALID`에 어떻게 보이나?
source "$(dirname "$0")/../lib-week.sh"
record "$0" "$@"
require_context
require_setup
selected="$(lab_kube -n "$NS_LAB" get pod -l app.kubernetes.io/name=w12-nobody -o name)"
[[ -z "$selected" ]] || die "무효 정책의 선택자에 해당하는 Pod가 있다"

# 명령 목적: toEndpoints와 toEntities를 한 규칙에 넣은 정책의 상태를 읽는다
owned_apply -n "$NS_LAB" -f - <<'EOF'
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: w12-invalid
spec:
  endpointSelector:
    matchLabels:
      app.kubernetes.io/name: w12-nobody
  egress:
    - toEndpoints:
        - matchLabels:
            externally-exposed: "true"
      toEntities:
        - world
EOF
sleep 5
lab_kube -n "$NS_LAB" get cnp w12-invalid
lab_kube -n "$NS_LAB" get cnp w12-invalid -o jsonpath='{.status.conditions[?(@.type=="Valid")].message}{"\n"}'
# [예상 - 미검증] apply는 성공하고 VALID는 False다. 메시지는 combining ... is not supported yet 형식이며 두 이름의 순서는 다를 수 있다
