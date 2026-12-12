#!/usr/bin/env bash
# LAB-05-E3 (읽기 전용): default 경로의 다음 홉과 cilium_host, cilium_net. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_pods

step "pod-a 의 경로와 장치"
kubectl exec pod-a -- ip route
kubectl exec pod-a -- ip link show eth0
step "kind-worker 의 cilium_host, cilium_net"
onnode ip -4 -br addr show dev cilium_host
onnode ip -d link show cilium_host
onnode ip -d link show cilium_net
