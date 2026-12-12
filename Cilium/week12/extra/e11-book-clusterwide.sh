#!/usr/bin/env bash
# LAB-12-E11 (쓰기, 클러스터 전체 정책, 책 p257~258). 선행: e8
# 책 저장소의 clusterwide-metrics.yaml(enableDefaultDeny 없음)은 모든 endpoint 를 잠그므로 적용하지 않는다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
trap 'owned_delete ccnp clusterwide-metrics' EXIT
mm="http://webserver-metrics.$NS_BOOK:9113/metrics"

step "네임스페이스 정책은 8080 만"
owned_delete ccnp clusterwide-metrics
owned_delete -n "$NS_BOOK" cnp
owned_apply -n "$NS_BOOK" -f "$M/webserver-8080-from-endpoints.yaml"
expect deny  "collector -> 9113 (ccnp 전)" http "$NS_METRICS" collector "$mm"

step "ccnp 추가"
owned_apply -f "$M/clusterwide-metrics-disabled-default-deny.yaml"
expect allow "collector -> 9113" http "$NS_METRICS" collector "$mm"
expect allow "test -> 8080" http "$NS_BOOK" test http://webserver
expect deny  "other -> 8080" http "$NS_BOOK" other http://webserver
expect allow "other -> kube-dns 조회 (다른 endpoint 는 안 잠김)" kubectl -n "$NS_BOOK" exec other -- dig +time=2 +tries=1 kubernetes.default.svc.cluster.local
# [예상 - 미검증] 표와 같다. enableDefaultDeny.ingress=false 라 다른 endpoint 는 잠기지 않는다. 틀리면: ccnp 의 status 를 본다
verdict
