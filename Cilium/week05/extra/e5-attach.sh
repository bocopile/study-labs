#!/usr/bin/env bash
# LAB-05-E5 (읽기 전용): 장치별 attach 목록은 본문 표와 같은가? 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_pods

step "kind-worker 에이전트의 bpftool net show"
agent bpftool net show
# [예상 - 미검증] lxc 장치마다 cil_from_container, cilium_host 와 cilium_net 에 cil_to_host, cilium_host egress 에 cil_from_host,
# cilium_vxlan 에 cil_from_overlay 와 cil_to_overlay, eth0 에 cil_from_netdev 와 cil_to_netdev(KPR True).
# lxc_health 는 health endpoint 의 노드 쪽 장치다. cil_to_container 는 endpoint routes 가 꺼져 안 보일 수 있다.
# 근거: 책 p79, loader 소스, AreDevicesRequired. 틀리면: 선택된 장치, attach 유형과 도구 표시, 로더 오류 로그 순으로 확인한다
