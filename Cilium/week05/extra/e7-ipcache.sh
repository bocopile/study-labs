#!/usr/bin/env bash
# LAB-05-E7 (읽기 전용): 경로표와 ipcache 의 터널 항목. 선행: common/kind/up.sh week05/extra
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "kind-worker 의 경로"
onnode ip route | grep -E 'cilium_host|cilium_vxlan' || echo "(해당 경로 없음)"
# 예상(미실행): 다른 두 노드의 PodCIDR이 cilium_vxlan이 아니라 cilium_host를 가리킨다
#   10.42.<상대>.0/24 via <kind-worker의 cilium_host IP> dev cilium_host ... mtu 1450
step "ipcache 의 hastunnel 행"
agent cilium-dbg bpf ipcache list | grep -i hastunnel || echo "(hastunnel 행 없음)"
# 예상(미실행): 위의 두 PodCIDR마다 상대 노드의 IP가 적힌 행
#   10.42.<상대>.0/24   identity=.. encryptkey=0 tunnelendpoint=<상대 노드 IP> flags=hastunnel
step "대조할 원격 노드의 PodCIDR"
kubectl get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{"  "}{.spec.ipam.podCIDRs}{"\n"}{end}'
# 예상(미실행): 노드 세 대와 각자의 PodCIDR. kind-worker를 뺀 두 대역이 위 두 출력에 나온 대역과 같다
#   kind-worker2  ["10.42.<상대>.0/24"]
