#!/usr/bin/env bash
# LAB-08-E3 (쓰기, 끝에서 원복): XDP acceleration best-effort 의 상태 줄과 로그. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

require_kernel 5.10 CONFIG_BPF_SYSCALL
step "적용 (native 값은 쓰지 않는다: 장치 로드 실패 때 agent 가 시작하지 못할 수 있다)"
trap 'lab_restore_helm xdp; status_line "XDP Acceleration"' EXIT
set_values xdp --set loadBalancer.acceleration=best-effort
status_line 'XDP Acceleration'
docker exec kind-worker ip -d link show eth0
kubectl -n kube-system logs "$(agent_on kind-worker)" -c cilium-agent --since=10m | grep -iE 'best-effort|xdp' | tail -20 || echo "관련 로그 없음"
# [예상 - 미검증] 상태 줄이 Disabled 가 아니다. eth0(veth)은 XDP 를 지원하므로 무시 로그가 없고 prog/xdp 가 보일 수 있다. 블로그(VM NIC 드라이버에 달림)와 다르다
# 근거: xdp.go, 커널 veth 의 XDP 지원. 틀리면: "ignoring due to best-effort mode" 로그를 기록한다. 켜졌다는 것은 성능 개선의 증거가 아니다
