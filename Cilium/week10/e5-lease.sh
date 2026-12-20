#!/usr/bin/env bash
# LAB-10-E5 (읽기 전용): Lease, holder, 에이전트의 L2 상태. 선행: e4
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_env_b

holder="$(lease_holder)"
[[ -n "$holder" ]] || die "Lease 가 없다. e4 를 먼저 한다"
echo "holder=$holder"
kubectl -n kube-system get lease -o name | grep l2announce
kubectl -n kube-system get lease -o yaml | grep -E 'holderIdentity|leaseDurationSeconds|leaseTransitions'
docker exec "$holder" ip -br link
step "holder 노드의 에이전트 (L2 항목은 holder 에만 있다)"
pod="$(agent_on "$holder")"
kubectl -n kube-system exec "$pod" -c cilium-agent -- cilium-dbg shell -- db/show l2-announce
kubectl -n kube-system exec "$pod" -c cilium-agent -- cilium-dbg shell -- db/show devices
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'k8s-client-(qps|burst)' || echo "k8s-client 키 없음"
kubectl -n kube-system logs "$pod" -c cilium-agent | grep -i -E 'l2|client-side throttling' | tail -n 20 || true
