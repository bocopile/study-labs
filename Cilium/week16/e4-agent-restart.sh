#!/usr/bin/env bash
# LAB-16-E4 (쓰기: 에이전트 DaemonSet 재시작): 재시작 중 새 연결 요청의 실패와 무응답 간격을 표본으로 센다. 선행: e3 (1.20.5)
# 복구 경로: 롤아웃이 끝나지 않거나 실패하면 스크립트가 재시작 전 리비전 번호로 되돌리는 명령을 알려 준다(kubectl rollout undo ds/cilium --to-revision=<번호>)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
need_ns
cilium status --wait
baseline

step "재시작 전 리비전 기록"
mapfile -t revs < <(kubectl -n kube-system rollout history ds/cilium | awk '$1 ~ /^[0-9]+$/ { print $1 }')
(( ${#revs[@]} > 0 )) || die "ds/cilium 의 리비전을 읽지 못했다"
before_rev="${revs[-1]}"
echo "재시작 전 리비전=$before_rev (복구: kubectl -n kube-system rollout undo ds/cilium --to-revision=$before_rev)"
trap 'rc=$?; (( rc == 0 )) || echo "복구: kubectl -n kube-system rollout undo ds/cilium --to-revision=$before_rev  (그 뒤 cilium status --wait)" >&2' EXIT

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
[[ "$FAILS_client" -eq 0 && "$FAILS_client_x" -eq 0 ]] || die "L4 요청 표본에 실패가 있다. 원인을 가르지 못하면 그대로 적는다"
