#!/usr/bin/env bash
# LAB-07-E9 (쓰기, 환경 B): 리다이렉트 상태 코드와 Location. 선행: e6. 본문 2편은 e10 다음에 실행한다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_gateway

owned_apply -n "$NS" -f "$M/redirect-route.yaml"
accepted() { [[ "$(kubectl -n "$NS" get httproute redirect-demo -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}')" == True ]]; }
wait_for 60 accepted || die "redirect-demo 가 Accepted 가 아니다"
ip="$(gw_ip my-gateway)"
redirected() { [[ "$(curl -s --max-time 2 -o /dev/null -w '%{http_code}' "http://$ip/path-and-status")" == 301 ]]; }
wait_for 30 redirected || echo "301 이 관찰되지 않는다. 아래 출력으로 확인한다"
for p in original-prefix path-and-status; do
  curl -s --max-time 5 -o /dev/null -w "$p exit=%{exitcode} http=%{http_code} location=%{redirect_url}\n" "http://$ip/$p" || true
done
