#!/usr/bin/env bash
# LAB-15-E6 (쓰기, 책 p308~311): webshop 플로우 필터와 deny-all-ingress. 선행: common/kind/up.sh week15. Relay 를 켠다
# 책의 microservices-demo 는 amd64 전용이라 manifests/webshop-arm64.yaml 로 대체한다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
ensure_ns webshop
owned_delete -n webshop cnp
owned_apply -n webshop -f "$M/webshop-arm64.yaml"
for d in frontend checkoutservice adservice emailservice loadgenerator; do kubectl -n webshop rollout status "deploy/$d" --timeout=180s; done
relay_on
relay_forward

step "네임스페이스, 라벨 필터"
sleep 10
hubble observe -n webshop --last 20
hubble observe -n webshop --label app=frontend --last 20
# [예상 - 미검증] loadgenerator -> frontend -> checkoutservice, adservice 플로우(책 p309). 틀리면: 호출 파드 로그

step "deny-all-ingress (책 p310)"
owned_apply -f "$M/deny-all-ingress-webshop.yaml"
sleep 15
hubble observe -n webshop -t drop --last 20
json="$(hubble observe -n webshop -t drop --last 200 -o json)"
echo "$json" | jq -r '.flow | select(.drop_reason_desc=="POLICY_DENIED") | (.source.pod_name + " -> " + .destination.pod_name)' | sort | uniq -c
# [예상 - 미검증] 모든 서비스 호출이 Policy denied DROPPED(책 p310~311). 틀리면: cnp VALID
echo "$json" | grep -q POLICY_DENIED || die "POLICY_DENIED 플로우가 없다"
owned_delete -n webshop cnp deny-all-ingress
