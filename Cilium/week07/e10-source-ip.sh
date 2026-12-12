#!/usr/bin/env bash
# LAB-07-E10 (읽기 전용): 백엔드가 받는 출발지 헤더. 선행: e8
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

ip="$(gw_ip my-gateway)"
step "VM 에서 보낸 요청"
curl -s --max-time 5 -w '\nhttp=%{http_code}\n' "http://$ip/echo" | grep -iE -A1 'X-Forwarded-For|X-Envoy-External-Address|X-Envoy-Internal|^http=' || echo "헤더 또는 응답 없음"
ip -4 -o addr show | awk '{print $2, $4}'
step "별도 컨테이너에서 보낸 요청"
docker run --rm --network kind "$NETSHOOT" sh -c "ip -4 -o addr show eth0 | awk '{print \$4}'; curl -s -m 5 http://$ip/echo" \
  | grep -iE -A1 'X-Forwarded-For|X-Envoy-External-Address|X-Envoy-Internal|/16' || echo "헤더 또는 응답 없음"
# [예상 - 미검증] X-Forwarded-For 가 각 요청자의 주소이고 사설 대역이면 X-Envoy-Internal: true. 근거: pkg/envoy/model.go, Envoy 헤더 문서. 틀리면: 응답 JSON 전체를 본다
