#!/usr/bin/env bash
# LAB-07-E10 (읽기 전용, 환경 B·D): 백엔드가 받는 출발지 헤더. 선행: e8(echo 앱과 /echo 경로). 본문 2편은 e9 앞에서 실행한다.
# 별도 컨테이너에서 보낸 요청도 본다(환경 D).
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_gateway

ip="$(gw_ip my-gateway)"
step "VM 에서 보낸 요청"
curl -s --max-time 5 -w '\nhttp=%{http_code}\n' "http://$ip/echo" | grep -iE -A1 'X-Forwarded-For|X-Envoy-External-Address|X-Envoy-Internal|^http=' || echo "헤더 또는 응답 없음"
ip -4 -o addr show | awk '{print $2, $4}'
step "별도 컨테이너에서 보낸 요청"
docker run --rm --network kind "$NETSHOOT" sh -c "ip -4 -o addr show eth0 | awk '{print \$4}'; curl -s -m 5 http://$ip/echo" \
  | grep -iE -A1 'X-Forwarded-For|X-Envoy-External-Address|X-Envoy-Internal|/16' || echo "헤더 또는 응답 없음"
