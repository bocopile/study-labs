#!/usr/bin/env bash
# LAB-05-E7 (읽기 전용): 경로표와 ipcache 의 터널 항목. 선행: common/kind/up.sh week05/extra
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "kind-worker 의 경로"
onnode ip route | grep -E 'cilium_host|cilium_vxlan' || echo "(해당 경로 없음)"
step "ipcache 의 hastunnel 행"
agent cilium-dbg bpf ipcache list | grep -i hastunnel || echo "(hastunnel 행 없음)"
step "대조할 원격 노드의 PodCIDR"
kubectl get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{"  "}{.spec.ipam.podCIDRs}{"\n"}{end}'
