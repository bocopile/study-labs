#!/usr/bin/env bash
# LAB-05-E5 (읽기 전용): 장치별 attach 목록은 본문 표와 같은가? 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_pods

step "kind-worker 에이전트의 bpftool net show"
agent bpftool net show
