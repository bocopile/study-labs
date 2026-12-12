#!/usr/bin/env bash
# LAB-05-E9 (읽기 전용): cilium-health 의 노드별 행. 선행: common/kind/up.sh week05/extra
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "kind-worker 에이전트의 health 상태"
agent cilium-health status --verbose
# [예상 - 미검증] 3노드이므로 블로그(자기 노드 행만)와 달리 노드 3개 행이 있고 localhost 표시는 kind-worker 다.
# probe 가 끝났다면 노드마다 Host connectivity 와 Endpoint connectivity 의 ICMP, HTTP 가 OK. 근거: troubleshooting.rst 예시(형식은 다를 수 있다).
# 틀리면: probe 전이면 몇 분 뒤 다시 본다. FAIL 이면 ICMP 와 TCP 4240, UDP 8472 를 먼저 본다
