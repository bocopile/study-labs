#!/usr/bin/env bash
# LAB-16-E4 (쓰기: 에이전트 DaemonSet 재시작): 재시작 중 Service IP 요청이 끊기는가. 선행: e3
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
need_ns
cilium status --wait
baseline

step "직전 revision (복구: kubectl -n kube-system rollout undo ds/cilium --to-revision=<번호>)"
kubectl -n kube-system rollout history ds/cilium | tail -n 3
t0="$(now)"
step "재시작"
date -u +%H:%M:%S
kubectl -n kube-system rollout restart ds/cilium
kubectl -n kube-system rollout status ds/cilium --timeout=300s
date -u +%H:%M:%S
cilium status --wait --wait-duration 5m
sleep 15   # 재시작 뒤 구간도 표본에 넣는다
t1="$(now)"
step "집계"
summary "$t0" "$t1"
[[ "$FAILS_client" -eq 0 && "$FAILS_client_x" -eq 0 ]] || die "L4 요청이 실패했다. 원인을 가르지 못하면 그대로 적는다"
