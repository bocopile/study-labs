#!/usr/bin/env bash
# LAB-12B-E2. 무효한 조합은 `VALID`에 어떻게 보이나? (환경 A, 쓰기: CiliumNetworkPolicy w12-invalid. 선행: LAB-12-E1. 선택자에 맞는 Pod가 없어야 한다)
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
valid="$(lab_kube -n "$NS_LAB" get cnp w12-invalid -o jsonpath='{.status.conditions[?(@.type=="Valid")].status}')"
message="$(lab_kube -n "$NS_LAB" get cnp w12-invalid -o jsonpath='{.status.conditions[?(@.type=="Valid")].message}')"
echo "OBSERVED: Valid=${valid:-없음} message=${message:-없음}"
echo "EXPECTED(책 p261과 소스 읽기, 실행 결과 아님): Valid=False, 메시지에 'combining ... is not supported yet' 형식의 문구"
if [[ "$valid" == False && "$message" == *combining* ]]; then
  echo "판정: Valid=False이고 메시지에 combining이 있다"
else
  echo "판정 보류: 아직 operator가 검증하지 않았거나 문구가 다르다. 위 출력을 직접 읽고 몇 초 뒤 다시 실행한다"
fi
