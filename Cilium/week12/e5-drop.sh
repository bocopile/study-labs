#!/usr/bin/env bash
# LAB-12-E5. 9113 요청이 drop 이벤트로 보이는가?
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
# [예상 - 미검증] drop (Policy denied)가 포함된 줄이 보이고 줄에 도착 endpoint 번호와 identity 쌍(출발->도착)이 찍힌다. 이 줄이 이번 9113 요청의 것인지는 줄의 도착 endpoint와 Pod IP, TCP 9113을 대조해 판단한다(에이전트의 모든 drop이 섞인다). 근거: v1.20.5 문서의 monitor 예시 출력. 틀리면: 줄이 비어 있으면 미관측으로 적는다. monitor 시작 전에 요청이 갔거나(sleep을 늘린다) 정책이 적용되지 않았거나 알림 설정 문제일 수 있고 이 블록만으로 가르지 못한다. 줄의 정확한 형식은 문서의 예와 다를 수 있다
[[ "$monitor_rc" == 0 || "$monitor_rc" == 124 ]] || die "monitor 종료 코드=$monitor_rc"
[[ "$rc" == 10 ]] || die "이번 9113 요청의 정책 drop을 확정하지 못했다"
