#!/usr/bin/env bash
# LAB-07-E8 (쓰기, 환경 B·D): 50/50 weight 분포를 1000회로 센다. 선행: e6
# echo 앱 매니페스트(Cilium v1.20.5 저장소)를 raw.githubusercontent.com 에서 받는다(환경 D). 앱은 Deployment/Service echo-1, echo-2 다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_gateway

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
