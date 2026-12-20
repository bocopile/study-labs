#!/usr/bin/env bash
# LAB-08-E4 (쓰기, 끝에서 원복): algorithm=maglev 의 상태 줄. 환경 B(kind 5노드). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b

trap 'restore_values maglev; status_line "Backend Selection"' EXIT
set_values maglev --set loadBalancer.algorithm=maglev
status_line 'Backend Selection'
