#!/usr/bin/env bash
# LAB-07-E4 (읽기 전용): 책의 L2 정책이 어느 노드를 고를 수 있나? 선행: common/kind/up.sh week07
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "control-plane 라벨"
kubectl get node -o wide
kubectl get node -l '!node-role.kubernetes.io/control-plane'
