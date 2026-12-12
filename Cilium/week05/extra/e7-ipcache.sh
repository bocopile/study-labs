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
# [예상 - 미검증] 3노드이므로 블로그(단일 노드, 항목 없음)와 반대다. 원격 두 노드의 PodCIDR 를 cilium_host 로 보내는 경로가 있고
# ipcache 에 그 PodCIDR 의 hastunnel 행(tunnelendpoint=원격 노드 IP)이 있다. 자기 PodCIDR 행에는 없다.
# 근거: node manager 는 원격 노드의 PodCIDR 만 올리고 ipcache listener 는 호스트 IP 가 로컬과 다를 때만 터널 상대를 넣는다(소스 읽기).
# 틀리면: ipcache 항목의 identity 와 대조해 따로 본다
