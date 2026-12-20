#!/usr/bin/env bash
# LAB-07-E4 (읽기 전용, 환경 B): 책의 L2 정책이 어느 노드를 고를 수 있나? 선행: common/kind/up.sh week07
# 정책은 적용하지 않는다. 정책 적용과 외부 요청은 x1-l2-external.sh(LAB-07-X1)가 한다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b

step "control-plane 라벨"
kubectl get node -o wide
kubectl get node -l '!node-role.kubernetes.io/control-plane'
