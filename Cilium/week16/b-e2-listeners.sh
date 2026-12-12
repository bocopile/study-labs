#!/usr/bin/env bash
# LAB-16B-E2 (읽기 전용): 노드의 실제 리스너와 Hubble 줄. 선행: common/kind/up.sh week16
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
for n in $(kind get nodes --name "$CLUSTER_NAME"); do
  echo "== $n"; docker exec "$n" ss -ltn | grep -E ':(9962|9963|9964|9965)\b' || echo "해당 리스너 없음"
done
kubectl -n kube-system get pod -l name=cilium-operator -o wide
kubectl -n kube-system get ds -o name | grep cilium
# [예상 - 미검증] 9964 는 노드 3대 모두, 9963 은 오퍼레이터 파드가 있는 노드 하나만(블로그는 단일 노드), 9962, 9965 는 없음
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep -i -E 'hubble|controller'
# [예상 - 미검증] Hubble Ok, Metrics: Disabled, Controller Status healthy
