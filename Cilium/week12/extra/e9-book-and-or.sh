#!/usr/bin/env bash
# LAB-12-E9 (환경 B, 쓰기, 책 p254~256): 규칙은 OR, 문장은 AND. '-' 하나의 차이. 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_book_base
m="http://webserver-metrics:9113/metrics"
mm="http://webserver-metrics.$NS_BOOK:9113/metrics"
w="http://webserver.$NS_BOOK"

step "규칙 2개 (test->8080, metrics/collector->9113)"
owned_apply -n "$NS_BOOK" -f "$M/webserver-ingress-all.yaml"
expect deny  "collector -> 8080" http "$NS_METRICS" collector "$w"
expect deny  "test -> 9113" http "$NS_BOOK" test "$m"
expect allow "test -> 8080" http "$NS_BOOK" test http://webserver
expect allow "collector -> 9113" http "$NS_METRICS" collector "$mm"

step "'-' 를 넣어 규칙이 둘로 갈라진 정책: from test OR to 8080"
owned_apply -n "$NS_BOOK" -f "$M/two-rules-or.yaml"
expect deny  "other -> 9113" http "$NS_BOOK" other "$m"
expect allow "test  -> 9113 (모든 포트)" http "$NS_BOOK" test "$m"
expect allow "other -> 8080 (누구나)" http "$NS_BOOK" other http://webserver
expect allow "collector -> 8080" http "$NS_METRICS" collector "$w"
verdict
