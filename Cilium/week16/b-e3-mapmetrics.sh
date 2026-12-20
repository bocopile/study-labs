#!/usr/bin/env bash
# LAB-16B-E3 (읽기 전용): 맵 압력 메트릭과 진단 명령 옵션. 선행: 1.20.5 클러스터. 인자 없이 쓰면 현재 폴더의 가장 최근 sysdump zip 이 있을 때만 파일 이름 몇 개를 낸다
# sysdump 를 만들지 않고 zip 안을 열어 보지도 않는다(파일 이름만 본다). 이름에는 노드와 Pod 이름이 들어 있어 mask.sh 를 거쳐 낸다. 내용 점검은 scan-sysdump.sh
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg metrics list -p bpf_map_pressure
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg metrics list -p bpf_map_capacity
cilium sysdump --help | grep -E -- '--(node-list|logs-since-time|logs-limit-bytes|quick|hubble-flows-count) ' || echo "sysdump 옵션을 찾지 못했다"
cilium connectivity test --help | grep -E -- '--(test|cleanup|single-node|collect-sysdump-on-failure|test-namespace) ' || echo "connectivity test 옵션을 찾지 못했다"
z="$(ls -t cilium-sysdump-*.zip 2>/dev/null | head -n 1 || true)"
if [[ -n "$z" ]]; then
  names="$(unzip -Z1 "$z" | grep -E 'helm-values|hubble-flows|configmap' || true)"
  echo "== sysdump zip 의 파일 이름(마스킹, 최대 10개)"
  head -n 10 <<<"$names" | bash "$W/mask.sh"
fi
