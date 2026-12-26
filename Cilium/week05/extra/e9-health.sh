#!/usr/bin/env bash
# LAB-05-E9 (읽기 전용): cilium-health 의 노드별 행. 선행: common/kind/up.sh week05/extra
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "kind-worker 에이전트의 health 상태"
agent cilium-health status --verbose
# 예상(미실행): 3/3 reachable, 노드 세 대의 행마다 ICMP와 HTTP가 OK
#   Cluster health:   3/3 reachable
#     kind-worker2:
#       Host connectivity to <노드 IP>:
#         ICMP to stack:   OK, RTT=..
#         HTTP to agent:   OK, RTT=..
#       Endpoint connectivity to <health IP>:   (같은 두 줄)
