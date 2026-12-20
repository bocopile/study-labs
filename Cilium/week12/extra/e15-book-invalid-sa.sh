#!/usr/bin/env bash
# LAB-12-E15 (환경 B, 쓰기, 책 p249~250, p261~263): 섞을 수 없는 문장, ServiceAccount 선택. 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_book_base
owned_delete -n "$NS_BOOK" cnp

step "toEndpoints 와 toEntities 를 한 규칙에"
owned_apply -n "$NS_BOOK" -f "$M/invalid-policy.yaml"
kubectl -n "$NS_BOOK" wait --for=condition=Valid=False cnp/invalid-policy --timeout=60s
kubectl -n "$NS_BOOK" get cnp invalid-policy -o jsonpath='{.status.conditions[*].message}{"\n"}'
owned_delete -n "$NS_BOOK" cnp invalid-policy

step "ServiceAccount 라벨로 선택"
owned_apply -n "$NS_BOOK" -f "$M/webserver-8080-serviceaccount.yaml"
owned_delete -n "$NS_BOOK" pod sa-client
owned_run -n "$NS_BOOK" sa-client --image=nicolaka/netshoot:v0.14 --restart=Never \
  --overrides='{"spec":{"serviceAccountName":"webserver-client"}}' -- sleep 3600
kubectl -n "$NS_BOOK" wait --for=condition=Ready pod/sa-client --timeout=180s
expect deny  "test(SA default) -> 8080" http "$NS_BOOK" test http://webserver
expect allow "sa-client(SA webserver-client) -> 8080" http "$NS_BOOK" sa-client http://webserver
owned_delete -n "$NS_BOOK" cnp
verdict
