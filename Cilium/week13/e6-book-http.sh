#!/usr/bin/env bash
# LAB-13-E6 (쓰기, 책 p268~270): method/path 규칙과 egress host 규칙. 선행: common/kind/up.sh week13. 뒤 절반은 외부 접속 필요
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "책의 webserver 와 클라이언트"
ensure_ns "$NS_BOOK"
owned_delete -n "$NS_BOOK" cnp
owned_apply -n "$NS_BOOK" -f "$M/webserver.yaml"
kubectl -n "$NS_BOOK" rollout status deploy/webserver --timeout=180s
for p in test other; do
  kubectl -n "$NS_BOOK" get pod "$p" >/dev/null 2>&1 || owned_run -n "$NS_BOOK" "$p" --image=nicolaka/netshoot:v0.14 \
    --restart=Never --labels="app.kubernetes.io/name=$p" -- sleep 3600
  kubectl -n "$NS_BOOK" wait --for=condition=Ready "pod/$p" --timeout=180s
done

step "ingress: GET /api 만"
owned_apply -n "$NS_BOOK" -f "$M/webserver-http-rule.yaml"
expect_code 403 "test GET /admin" "$NS_BOOK" test http://webserver/admin
expect_code 200 "test GET /api"   "$NS_BOOK" test http://webserver/api
expect_code 403 "test GET /"      "$NS_BOOK" test http://webserver/
expect_code 403 "test POST /api"  "$NS_BOOK" test -X POST http://webserver/api
expect_code 000 "other GET /api (L3/L4 에서 drop)" "$NS_BOOK" other http://webserver/api
# [예상 - 미검증] L7 불일치는 403, 허용 안 된 출발지는 응답 없음(책 p269~270). 틀리면: cnp VALID, cilium-envoy 로그

step "egress: Host 가 example.com 인 HTTP 만"
owned_delete -n "$NS_BOOK" cnp
owned_apply -n "$NS_BOOK" -f "$M/http-egress-policy.yaml"
expect_code 403 "test GET http://cilium.io" "$NS_BOOK" test http://cilium.io
expect_code 200 "test GET http://example.com" "$NS_BOOK" test http://example.com
# [예상 - 미검증] 표와 같다. 외부 접속이 없으면 BLOCKED
owned_delete -n "$NS_BOOK" cnp
verdict
