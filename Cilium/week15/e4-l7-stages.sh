#!/usr/bin/env bash
# LAB-15-E4 (쓰기): 같은 curl 이 정책 단계마다 어떻게 찍히는가. 선행: common/kind/up.sh week15. 외부 접속 필요. 네임스페이스는 e5, e8 이 쓴다
# 공유 로그 비식별화: 텍스트는 mask_text, JSON 은 mask_flows 로 IP, MAC, 노드 이름, 시각, URL 쿼리, 헤더 값을 지운 뒤 낸다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b
req() { kubectl -n hubble-l7 exec client -- curl -s -o /dev/null -m 5 -w '%{http_code}\n' http://example.com; }
flows() { agent_exec hubble observe -n hubble-l7 --last 30 | mask_text; }

step "1단계: 정책 없음"
ensure_ns hubble-l7
owned_delete -n hubble-l7 cnp
run_pod hubble-l7 client curlimages/curl:8.16.0 app=client sleep 86400
kubectl -n hubble-l7 wait --for=condition=Ready pod/client --timeout=180s
[[ "$(req)" == 200 ]] || die "정책 전 요청이 200 이 아니다 (외부 접속)"
flows

step "2단계: DNS 가시성 (책 p314)"
owned_apply -f "$M/dns-visibility.yaml"
kubectl -n hubble-l7 wait --for=condition=Valid cnp/dns-visibility --timeout=60s
sleep 10
req
flows

step "3단계: HTTP 가시성 (책 p315)"
owned_apply -f "$M/http-visibility.yaml"
kubectl -n hubble-l7 wait --for=condition=Valid cnp/http-visibility --timeout=60s
sleep 10
req
flows
step "HTTP 플로우 JSON (마스킹)"
json="$(agent_exec hubble observe -n hubble-l7 --protocol http --last 500 -o json)"
mask_flows <<<"$json"
jq -e 'select(.flow.l7.http.method == "GET")' <<<"$json" >/dev/null || die "http.method 가 있는 플로우가 없다"
