#!/usr/bin/env bash
# LAB-10-E1 (읽기 전용): 노드 라벨, KPR, 기능 설정. 선행: common/kind/up.sh week10
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "노드와 라벨"
kubectl get node -o wide
kubectl get node -l node-role.kubernetes.io/control-plane -o name
step "에이전트 상태와 설정"
kubectl -n kube-system exec "$(agent_on kind-worker)" -c cilium-agent -- cilium-dbg status | grep -i KubeProxyReplacement
kubectl -n kube-system exec "$(agent_on kind-worker)" -c cilium-agent -- cilium-dbg config --all \
  | grep -E 'EnableL2Announcements|KubeProxyReplacement|EnableExternalIPs'
# [예상 - 미검증] 노드 3대, control-plane 라벨은 1대(블로그 단일 노드와 다름), KPR True, EnableL2Announcements false. 틀리면: helm get values
