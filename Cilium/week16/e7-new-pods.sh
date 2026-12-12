#!/usr/bin/env bash
# LAB-16-E7 (쓰기: 에이전트 재시작, Pod 생성): 재시작 중 만든 새 Pod. 선행: e3
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
need_ns
cilium status --wait
pods=(probe-1 probe-2 probe-3 probe-4 probe-5 probe-6)
owned_delete -n "$NS" pod "${pods[@]}"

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
# [예상 - 미검증] 에이전트 부재가 30초를 넘긴 Pod 만 FailedCreatePodSandBox('unable to connect to Cilium agent') 뒤 Running. 넘지 않으면 시작이 늦을 뿐이다(가설의 반증이 아니다)
owned_delete --no-wait -n "$NS" pod "${pods[@]}"
