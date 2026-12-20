#!/usr/bin/env bash
# LAB-15-E1 (읽기 전용): 에이전트 안의 hubble. 선행: common/kind/up.sh week15
# 공유 로그 비식별화: 텍스트 출력의 IP는 mask_text 로 가리고, JSON 은 값을 내지 않고 필드 이름만 낸다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b

step "서버 상태"
agent_exec hubble status
step "최근 플로우 (IP 는 <ip> 로 가림)"
agent_exec hubble observe --last 50 | mask_text
step "필드 마스크 비교 (값은 내지 않고 필드 이름만)"
echo "전체 필드:"
agent_exec hubble observe --first 3 -o json | jq -c '.flow | keys'
echo "--field-mask time,verdict:"
agent_exec hubble observe --first 3 -o json --field-mask time,verdict | jq -c '.flow | keys'
