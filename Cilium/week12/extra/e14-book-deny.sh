#!/usr/bin/env bash
# LAB-12-E14 (환경 B, 쓰기, 책 p265~266): deny 는 allow 보다 우선한다. 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_book_base
owned_delete -n "$NS_BOOK" cnp

step "allow(test -> 8080)만"
owned_apply -n "$NS_BOOK" -f "$M/webserver-8080-from-endpoints.yaml"
expect deny  "other -> 8080" http "$NS_BOOK" other http://webserver
expect allow "test -> 8080" http "$NS_BOOK" test http://webserver

step "같은 흐름에 deny 추가"
owned_apply -n "$NS_BOOK" -f "$M/deny-test-client.yaml"
expect deny "test -> 8080 (deny 우선)" http "$NS_BOOK" test http://webserver
owned_delete -n "$NS_BOOK" cnp
verdict
