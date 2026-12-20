#!/usr/bin/env bash
# LAB-12-E5. 9113 요청이 drop 이벤트로 보이는가? (환경 A, 요청 1건을 보낸다. 선행: E1, E2 정책)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_setup
require_port_policy

drop_log="$(mktemp /tmp/w12-drop.XXXXXX)"
trap 'rm -f -- "$drop_log"' EXIT
timeout 15 kubectl --context "$LAB_KUBE_CONTEXT" -n kube-system exec ds/cilium -c cilium-agent -- \
  cilium-dbg monitor --type drop >"$drop_log" 2>&1 &
monitor_pid=$!
sleep 4
rc=0
probe_port 9113 1 || rc=$?
monitor_rc=0
wait "$monitor_pid" || monitor_rc=$?
cat "$drop_log"
[[ "$monitor_rc" == 0 || "$monitor_rc" == 124 ]] || die "monitor 종료 코드=$monitor_rc"
[[ "$rc" == 10 ]] || die "이번 9113 요청의 정책 drop을 확정하지 못했다"
