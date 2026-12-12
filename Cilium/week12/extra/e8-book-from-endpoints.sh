#!/usr/bin/env bash
# LAB-12-E8 (쓰기, 책 p244~254): 한 규칙 안의 문장은 AND 다. 선행: common/kind/up.sh week12/extra
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "책의 webserver(3 replica)와 클라이언트"
ensure_ns "$NS_BOOK"; ensure_ns "$NS_METRICS"
owned_apply -n "$NS_BOOK" -f "$M/webserver.yaml"
owned_apply -f "$M/book-clients.yaml"
kubectl -n "$NS_BOOK" rollout status deploy/webserver --timeout=180s
kubectl -n "$NS_BOOK" wait --for=condition=Ready pod/test pod/other --timeout=180s
kubectl -n "$NS_METRICS" wait --for=condition=Ready pod/collector --timeout=180s
owned_delete -n "$NS_BOOK" cnp
owned_delete ccnp clusterwide-metrics kube-api-deny

step "from test AND to 8080"
owned_apply -n "$NS_BOOK" -f "$M/webserver-8080-from-endpoints.yaml"
m="http://webserver-metrics:9113/metrics"
expect deny  "other -> 8080" http "$NS_BOOK" other http://webserver
expect allow "test  -> 8080" http "$NS_BOOK" test http://webserver
expect deny  "test  -> 9113" http "$NS_BOOK" test "$m"
expect deny  "collector -> 9113" http "$NS_METRICS" collector "http://webserver-metrics.$NS_BOOK:9113/metrics"
# [예상 - 미검증] 표와 같다. 근거: 책 p254. 8080 은 Service 80 이 아니라 Pod 포트다. 틀리면: DNS(egress 제한 없음)와 endpoint 상태를 본다
verdict
