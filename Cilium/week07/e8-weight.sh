#!/usr/bin/env bash
# LAB-07-E8 (쓰기): 50/50 weight 분포를 1000회로 센다. 선행: e6
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "echo 앱과 라우트"
owned_apply -n "$NS" -f "https://raw.githubusercontent.com/cilium/cilium/v$CILIUM_VERSION/examples/kubernetes/gateway/echo-basic.yaml"
kubectl -n "$NS" wait --for=condition=Ready pod -l 'app in (echo-1,echo-2)' --timeout=180s
owned_apply -n "$NS" -f "$M/lb-route.yaml"
ip="$(gw_ip my-gateway)"
ready() { [[ "$(curl -s --max-time 2 -o /dev/null -w '%{http_code}' "http://$ip/echo")" == 200 ]]; }
wait_for 60 ready || die "/echo 가 200 이 아니다"

step "1000회"
body="$(mktemp)"; trap 'rm -f "$body"' EXIT
fail=0
for i in $(seq 1 1000); do
  code="$(curl -s --max-time 2 -o "$body" -w '%{http_code}' "http://$ip/echo")" || true
  pod="$(grep -oE '"pod": *"echo-[12]' "$body" 2>/dev/null | head -1)" || true
  if [[ "$code" == 200 && -n "$pod" ]]; then
    fail=0; echo "$pod"
  else
    fail=$((fail + 1)); echo "FAIL http=$code"
    (( fail < 10 )) || { echo "STOP at $i"; break; }
  fi
done | sort | uniq -c
# [예상 - 미검증] echo-1, echo-2 합이 1000 이고 각각 500 근처. 근거: weight 50/50, 책 p131. 틀리면: 한쪽이 0 이면 Route 조건과 백엔드 준비를 본다
