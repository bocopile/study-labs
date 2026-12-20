#!/usr/bin/env bash
# LAB-08-E3 (쓰기, 끝에서 원복): XDP acceleration best-effort 의 상태 줄과 로그. 환경 B(kind 5노드). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b

require_kernel 5.10 CONFIG_BPF_SYSCALL
step "적용 (native 값은 쓰지 않는다: 장치 로드 실패 때 agent 가 시작하지 못할 수 있다)"
trap 'restore_values xdp; status_line "XDP Acceleration"' EXIT
set_values xdp --set loadBalancer.acceleration=best-effort
status_line 'XDP Acceleration'
docker exec kind-worker ip -d link show eth0
kubectl -n kube-system logs "$(agent_on kind-worker)" -c cilium-agent --since=10m | grep -iE 'best-effort|xdp' | tail -20 || echo "관련 로그 없음"
