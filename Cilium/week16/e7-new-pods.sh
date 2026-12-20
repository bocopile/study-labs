#!/usr/bin/env bash
# LAB-16-E7 (쓰기: 에이전트 재시작, Pod 생성): 재시작 중 만든 새 Pod. 선행: e3 (1.20.5)
# 에이전트 DaemonSet 을 재시작하고 5초 간격으로 Pod 6개(curlimages/curl, 60초 sleep)를 만든다. 복구: 롤아웃이 끝나지 않으면 e4 와 같이 kubectl rollout undo 를 쓴다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
need_ns
cilium status --wait
pods=(probe-1 probe-2 probe-3 probe-4 probe-5 probe-6)
owned_delete -n "$NS" pod "${pods[@]}"
mapfile -t revs < <(kubectl -n kube-system rollout history ds/cilium | awk '$1 ~ /^[0-9]+$/ { print $1 }')
(( ${#revs[@]} > 0 )) || die "ds/cilium 의 리비전을 읽지 못했다"
before_rev="${revs[-1]}"
trap 'rc=$?; (( rc == 0 )) || echo "복구: kubectl -n kube-system rollout undo ds/cilium --to-revision=$before_rev  (그 뒤 cilium status --wait, 남은 Pod 는 week16/cleanup.sh)" >&2' EXIT

date -u +%H:%M:%S
kubectl -n kube-system rollout restart ds/cilium
for p in "${pods[@]}"; do
  owned_run -n "$NS" "$p" --image=curlimages/curl:8.16.0 --restart=Never -- sleep 60
  sleep 5
done
kubectl -n kube-system rollout status ds/cilium --timeout=300s
date -u +%H:%M:%S
cilium status --wait --wait-duration 5m
kubectl -n "$NS" get pod -o wide
kubectl -n "$NS" get events --sort-by=.lastTimestamp | grep -i "sandbox\|unable to connect" || echo "샌드박스 오류 이벤트 없음"
owned_delete --no-wait -n "$NS" pod "${pods[@]}"
