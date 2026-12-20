#!/usr/bin/env bash
# LAB-08-E1 (읽기 전용): 변경 전 기준값. 환경 B(kind 5노드). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b read

step "커널과 노드 NIC"
uname -r
grep -E '^CONFIG_(NETKIT|BPF_SYSCALL|XDP_SOCKETS|NET_SCH_BPF)=' "/boot/config-$(uname -r)" || true
docker exec kind-worker ip -d link show eth0

step "상태 줄"
status_line 'Mode|DSR Dispatch Mode|Backend Selection|XDP Acceleration|Masquerading|Routing|Device Mode'
dbg kind-worker status | grep KubeProxyReplacement

step "Helm 값 (원복 기준)"
helm -n kube-system list
helm -n kube-system get values cilium
