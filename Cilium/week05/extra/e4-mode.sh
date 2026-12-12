#!/usr/bin/env bash
# LAB-05-E4 (읽기 전용): 라우팅 모드, attach 방식, host routing. 선행: common/kind/up.sh week05/extra
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "에이전트 상태"
agent cilium-dbg status --verbose | grep -E 'Routing|Attach Mode|Masquerading'
step "설정 맵"
kubectl -n kube-system get cm cilium-config -o yaml |
  grep -E 'routing-mode|tunnel-protocol|enable-tcx|enable-endpoint-routes|auto-direct-node-routes|ipv4-native-routing-cidr|enable-host-legacy-routing'
uname -r
# [예상 - 미검증] Routing 에 Network: Tunnel [vxlan], Host: Legacy(masquerading 이 iptables 라 BPF host routing 요건 미달), Attach Mode TCX(노드 수준 표시).
# routing-mode tunnel, tunnel-protocol vxlan, enable-tcx true. enable-endpoint-routes 는 없거나 false.
# 근거: values.yaml, v1.20.5 client.go 와 차트 기본값, tuning 문서. 틀리면: 본문의 해당 문장이 이 환경에 적용되지 않는다
