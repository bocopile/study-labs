#!/usr/bin/env bash
# LAB-11-E1 (읽기 전용): masquerading 모드, KPR, 커널. 선행: common/kind/up.sh week11
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_week11

step "상태 줄과 커널"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep -E 'Masquerading|KubeProxyReplacement'
uname -r

step "egress 노드의 라벨과 taint"
kubectl get nodes -o custom-columns='NAME:.metadata.name,KUBELET:.status.nodeInfo.kubeletVersion,EGRESS:.metadata.labels.egress-node,TAINT:.spec.taints[*].key'
