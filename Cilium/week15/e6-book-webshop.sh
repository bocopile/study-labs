#!/usr/bin/env bash
# LAB-15-E6 (쓰기, 책 p308~311): webshop 플로우 필터와 deny-all-ingress. 선행: common/kind/up.sh week15. Relay 를 켠다
# 책의 microservices-demo 는 amd64 전용이라 manifests/webshop-arm64.yaml 로 대체한다
# 공유 로그 비식별화: 텍스트 출력은 mask_text, JSON 은 파드 이름 쌍의 개수만 낸다. deny-all-ingress 는 끝나거나 멈출 때 지운다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b
drop_policy() { owned_delete -n webshop cnp deny-all-ingress; }
add_exit drop_policy
ensure_ns webshop
owned_delete -n webshop cnp
owned_apply -n webshop -f "$M/webshop-arm64.yaml"
for d in frontend checkoutservice adservice emailservice loadgenerator; do kubectl -n webshop rollout status "deploy/$d" --timeout=180s; done
relay_on
relay_forward

step "네임스페이스, 라벨 필터 (IP 는 가림)"
sleep 10
hubble observe -n webshop --last 20 | mask_text
hubble observe -n webshop --label app=frontend --last 20 | mask_text

step "deny-all-ingress (책 p310)"
owned_apply -f "$M/deny-all-ingress-webshop.yaml"
sleep 15
hubble observe -n webshop -t drop --last 20 | mask_text
json="$(hubble observe -n webshop -t drop --last 200 -o json)"
jq -r '.flow | select(.drop_reason_desc=="POLICY_DENIED") | (.source.pod_name + " -> " + .destination.pod_name)' <<<"$json" | sort | uniq -c
grep -q POLICY_DENIED <<<"$json" || die "POLICY_DENIED 플로우가 없다"
