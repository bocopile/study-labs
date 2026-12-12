#!/usr/bin/env bash
# LAB-12-E15 (쓰기, 책 p249~250, p261~263): 섞을 수 없는 문장, ServiceAccount 선택. 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
owned_delete -n "$NS_BOOK" cnp

step "toEndpoints 와 toEntities 를 한 규칙에"
owned_apply -n "$NS_BOOK" -f "$M/invalid-policy.yaml"
kubectl -n "$NS_BOOK" wait --for=condition=Valid=False cnp/invalid-policy --timeout=60s
kubectl -n "$NS_BOOK" get cnp invalid-policy -o jsonpath='{.status.conditions[*].message}{"\n"}'
# [예상 - 미검증] VALID False 와 'combining ToEndpoints and ToEntities is not supported' 계열 메시지(책 p261). 틀리면: 1.20.5 가 조합을 받거나 적용 단계에서 거부한다. 그대로 적는다
owned_delete -n "$NS_BOOK" cnp invalid-policy

step "ServiceAccount 라벨로 선택"
owned_apply -n "$NS_BOOK" -f "$M/webserver-8080-serviceaccount.yaml"
owned_delete -n "$NS_BOOK" pod sa-client
owned_run -n "$NS_BOOK" sa-client --image=nicolaka/netshoot:v0.14 --restart=Never \
  --overrides='{"spec":{"serviceAccountName":"webserver-client"}}' -- sleep 3600
kubectl -n "$NS_BOOK" wait --for=condition=Ready pod/sa-client --timeout=180s
expect deny  "test(SA default) -> 8080" http "$NS_BOOK" test http://webserver
expect allow "sa-client(SA webserver-client) -> 8080" http "$NS_BOOK" sa-client http://webserver
# [예상 - 미검증] 표와 같다. 틀리면: cilium-dbg identity list 에서 serviceaccount 라벨 표기를 본다
owned_delete -n "$NS_BOOK" cnp
verdict
