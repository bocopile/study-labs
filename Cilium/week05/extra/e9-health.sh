#!/usr/bin/env bash
# LAB-05-E9 (읽기 전용): cilium-health 의 노드별 행. 선행: common/kind/up.sh week05/extra
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "kind-worker 에이전트의 health 상태"
agent cilium-health status --verbose
