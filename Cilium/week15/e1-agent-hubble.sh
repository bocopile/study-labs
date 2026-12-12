#!/usr/bin/env bash
# LAB-15-E1 (읽기 전용): 에이전트 안의 hubble. 선행: common/kind/up.sh week15
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "서버 상태"
agent_exec hubble status
# [예상 - 미검증] Healthcheck Ok, Max Flows 4095(v1.20.5 defaults.go, 책 p306). 다중 노드라 이 값은 kind-worker 하나의 것이다. 틀리면: hubble-event-buffer-capacity
step "최근 플로우"
agent_exec hubble observe --last 50
# [예상 - 미검증] 방향, 출발과 도착, 관측 지점, 판정. 틀리면: 표기가 책(v1.18)과 다르다
step "필드 마스크 비교"
agent_exec hubble observe --first 3 -o json
agent_exec hubble observe --first 3 -o json --field-mask time,verdict
# [예상 - 미검증] 둘째 출력에는 time 과 verdict 만. 틀리면: hubble 버전과 옵션 이름
