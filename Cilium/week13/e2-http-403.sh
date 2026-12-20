#!/usr/bin/env bash
# LAB-13-E2 (쓰기, 환경 B): HTTP 규칙의 403 과 백엔드가 보는 출처 IP. 선행: common/kind/up.sh week13
# 이미지(nginx, netshoot)를 받으므로 VM 의 외부 접속이 필요하다(환경 D). 출력에 파드와 노드의 내부 IP가 들어간다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_l7

step "백엔드(kind-worker)와 클라이언트(kind-worker2), 정책 전"
ensure_ns "$NS_LAB"
owned_delete -n "$NS_LAB" cnp
require_no_foreign_cnp "$NS_LAB"
owned_apply -n "$NS_LAB" -f "$M/blog-web.yaml"
kubectl -n "$NS_LAB" rollout status deploy/web --timeout=180s
kubectl -n "$NS_LAB" wait --for=condition=Ready pod/client --timeout=180s
expect_code 404 "GET /baseline-before-policy" "$NS_LAB" client http://web/baseline-before-policy

step "L7 정책"
owned_apply -n "$NS_LAB" -f "$M/blog-web-http.yaml"
expect_code 403 "GET /other" "$NS_LAB" client http://web/other
expect_code 200 "GET /" "$NS_LAB" client http://web/
kubectl -n "$NS_LAB" exec client -- curl -sS -D - -o /dev/null http://web/other

step "출처 IP"
client_ip="$(kubectl -n "$NS_LAB" get pod client -o jsonpath='{.status.podIP}')"
echo "client pod IP: $client_ip"
log="$(kubectl -n "$NS_LAB" logs deploy/web | tail -n 5)"; echo "$log"
kubectl get ciliumnode -o json | jq -r '.items[] | .metadata.name + " " + ([.spec.addresses[] | .type + "=" + .ip] | join(" "))'
last_src="$(echo "$log" | grep '"GET / ' | tail -n 1 | awk '{print $1}' || true)"
echo "GET / 의 출처 IP: ${last_src:-없음}  (클라이언트 IP 와 같으면 책과 다르다)"

step "정책 맵의 프록시 포트와 TPROXY (서버 노드)"
pod="$(kubectl -n "$NS_LAB" get pod -l app=web -o jsonpath='{.items[0].metadata.name}')"
agent_exec "$NS_LAB" "$pod" cilium-dbg bpf policy get --all
docker exec kind-worker iptables -t mangle -S CILIUM_PRE_mangle | grep TPROXY || echo "TPROXY 줄 없음"
verdict
