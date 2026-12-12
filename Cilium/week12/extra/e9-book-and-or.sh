#!/usr/bin/env bash
# LAB-12-E9 (쓰기, 책 p254~256): 규칙은 OR, 문장은 AND. '-' 하나의 차이. 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
m="http://webserver-metrics:9113/metrics"
mm="http://webserver-metrics.$NS_BOOK:9113/metrics"
w="http://webserver.$NS_BOOK"

step "규칙 2개 (test->8080, metrics/collector->9113)"
owned_apply -n "$NS_BOOK" -f "$M/webserver-ingress-all.yaml"
expect deny  "collector -> 8080" http "$NS_METRICS" collector "$w"
expect deny  "test -> 9113" http "$NS_BOOK" test "$m"
expect allow "test -> 8080" http "$NS_BOOK" test http://webserver
expect allow "collector -> 9113" http "$NS_METRICS" collector "$mm"
# [예상 - 미검증] 표와 같다(책 p255). 틀리면: 네임스페이스 이름이 정확히 metrics 인지 본다

step "'-' 를 넣어 규칙이 둘로 갈라진 정책: from test OR to 8080"
owned_apply -n "$NS_BOOK" -f "$M/two-rules-or.yaml"
expect deny  "other -> 9113" http "$NS_BOOK" other "$m"
expect allow "test  -> 9113 (모든 포트)" http "$NS_BOOK" test "$m"
expect allow "other -> 8080 (누구나)" http "$NS_BOOK" other http://webserver
expect allow "collector -> 8080" http "$NS_METRICS" collector "$w"
# [예상 - 미검증] 표와 같다(책 p256). 틀리면: 적용된 cnp 의 ingress 항목 수를 -o yaml 로 센다
verdict
