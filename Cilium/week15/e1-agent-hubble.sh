#!/usr/bin/env bash
# LAB-15-E1 (읽기 전용): 에이전트 안의 hubble. 선행: common/kind/up.sh week15
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "서버 상태"
agent_exec hubble status
step "최근 플로우"
agent_exec hubble observe --last 50
step "필드 마스크 비교"
agent_exec hubble observe --first 3 -o json
agent_exec hubble observe --first 3 -o json --field-mask time,verdict
