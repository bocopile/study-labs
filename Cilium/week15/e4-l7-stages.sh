#!/usr/bin/env bash
# LAB-15-E4 (쓰기): 같은 curl 이 정책 단계마다 어떻게 찍히는가. 선행: common/kind/up.sh week15. 외부 접속 필요. 네임스페이스는 e5, e8 이 쓴다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
req() { kubectl -n hubble-l7 exec client -- curl -s -o /dev/null -m 5 -w '%{http_code}\n' http://example.com; }
flows() { agent_exec hubble observe -n hubble-l7 --last 30; }

step "1단계: 정책 없음"
ensure_ns hubble-l7
owned_delete -n hubble-l7 cnp
run_pod hubble-l7 client curlimages/curl:8.16.0 app=client sleep 86400
kubectl -n hubble-l7 wait --for=condition=Ready pod/client --timeout=180s
[[ "$(req)" == 200 ]] || die "정책 전 요청이 200 이 아니다 (외부 접속)"
flows
# [예상 - 미검증] 목적지가 IP:80 (world) (책 p313). 틀리면: 이전 DNS 이력이 남아 있을 수 있다

step "2단계: DNS 가시성 (책 p314)"
owned_apply -f "$M/dns-visibility.yaml"
kubectl -n hubble-l7 wait --for=condition=Valid cnp/dns-visibility --timeout=60s
sleep 10
req
flows
# [예상 - 미검증] 200, example.com 이름과 DNS 줄. 틀리면: 정책 판정, DNS 응답 순

step "3단계: HTTP 가시성 (책 p315)"
owned_apply -f "$M/http-visibility.yaml"
kubectl -n hubble-l7 wait --for=condition=Valid cnp/http-visibility --timeout=60s
sleep 10
req
flows
# [예상 - 미검증] http-request, http-response(책 p316)
step "HTTP 플로우 JSON"
json="$(agent_exec hubble observe -n hubble-l7 --protocol http --last 500 -o json)"; echo "$json"
echo "$json" | jq -e 'select(.flow.l7.http.method == "GET")' >/dev/null || die "http.method 가 있는 플로우가 없다"
