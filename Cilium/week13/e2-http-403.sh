#!/usr/bin/env bash
# LAB-13-E2 (쓰기): HTTP 규칙의 403 과 백엔드가 보는 출처 IP. 선행: common/kind/up.sh week13
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "백엔드(kind-worker)와 클라이언트(kind-worker2), 정책 전"
ensure_ns "$NS_LAB"
owned_delete -n "$NS_LAB" cnp
owned_apply -n "$NS_LAB" -f "$M/blog-web.yaml"
kubectl -n "$NS_LAB" rollout status deploy/web --timeout=180s
kubectl -n "$NS_LAB" wait --for=condition=Ready pod/client --timeout=180s
expect_code 404 "GET /baseline-before-policy" "$NS_LAB" client http://web/baseline-before-policy
# [예상 - 미검증] 404(nginx 기본 페이지에 없는 경로). 틀리면: Service endpoint 를 본다

step "L7 정책"
owned_apply -n "$NS_LAB" -f "$M/blog-web-http.yaml"
expect_code 403 "GET /other" "$NS_LAB" client http://web/other
expect_code 200 "GET /" "$NS_LAB" client http://web/
kubectl -n "$NS_LAB" exec client -- curl -sS -D - -o /dev/null http://web/other
# [예상 - 미검증] 403 과 server: envoy 헤더(책 p269). 틀리면: E1 의 enable-l7-proxy 와 cnp VALID 를 본다

step "출처 IP"
client_ip="$(kubectl -n "$NS_LAB" get pod client -o jsonpath='{.status.podIP}')"
echo "client pod IP: $client_ip"
log="$(kubectl -n "$NS_LAB" logs deploy/web | tail -n 5)"; echo "$log"
kubectl get ciliumnode -o json | jq -r '.items[] | .metadata.name + " " + ([.spec.addresses[] | .type + "=" + .ip] | join(" "))'
# [예상 - 미검증] 로그에 /other 줄이 없고, GET / 의 출처는 클라이언트 IP 가 아니라 CiliumInternalIP 중 하나(책 p271). 어느 노드의 것인지는 다중 노드에서 그대로 기록한다. 403 과 따로 판정한다
last_src="$(echo "$log" | grep '"GET / ' | tail -n 1 | awk '{print $1}' || true)"
echo "GET / 의 출처 IP: ${last_src:-없음}  (클라이언트 IP 와 같으면 책과 다르다)"

step "정책 맵의 프록시 포트와 TPROXY (서버 노드)"
pod="$(kubectl -n "$NS_LAB" get pod -l app=web -o jsonpath='{.items[0].metadata.name}')"
agent_exec "$NS_LAB" "$pod" cilium-dbg bpf policy get --all
docker exec kind-worker iptables -t mangle -S CILIUM_PRE_mangle | grep TPROXY || echo "TPROXY 줄 없음"
# [예상 - 미검증] 80/TCP 항목의 PROXY PORT 가 NONE 이 아니고 TPROXY 줄에 'cilium: TPROXY to host' 주석. 틀리면: bpf.tproxy 설정을 본다
verdict
