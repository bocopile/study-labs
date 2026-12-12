#!/usr/bin/env bash
# LAB-08-E4 (쓰기, 끝에서 원복): algorithm=maglev 의 상태 줄. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

trap 'lab_restore_helm maglev; status_line "Backend Selection"' EXIT
set_values maglev --set loadBalancer.algorithm=maglev
status_line 'Backend Selection'
