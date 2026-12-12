#!/usr/bin/env bash
# LAB-16B-E3 (읽기 전용): 맵 압력 메트릭과 진단 명령 옵션. 선행: common/kind/up.sh week16
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg metrics list -p bpf_map_pressure
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg metrics list -p bpf_map_capacity
cilium sysdump --help | grep -E -- '--(node-list|logs-since-time|logs-limit-bytes|quick|hubble-flows-count) '
cilium connectivity test --help | grep -E -- '--(test|cleanup|single-node|collect-sysdump-on-failure|test-namespace) '
z="$(ls -t cilium-sysdump-*.zip 2>/dev/null | head -1)" || true
if [[ -n "$z" ]]; then unzip -l "$z" | grep -E 'helm-values|hubble-flows|configmap' | head; fi
