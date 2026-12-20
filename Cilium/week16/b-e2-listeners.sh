#!/usr/bin/env bash
# LAB-16B-E2 (읽기 전용): 노드의 실제 리스너와 Hubble 줄. 선행: 1.20.5 클러스터
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
for n in $(kind get nodes --name "$CLUSTER_NAME"); do
  echo "== $n"; docker exec "$n" ss -ltn | grep -E ':(9962|9963|9964|9965)\b' || echo "해당 리스너 없음"
done
kubectl -n kube-system get pod -l name=cilium-operator -o wide
kubectl -n kube-system get ds -o name | grep cilium
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep -i -E 'hubble|controller' || echo "Hubble, controller 줄 없음"
