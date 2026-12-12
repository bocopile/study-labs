#!/usr/bin/env bash
# LAB-08-E1 (읽기 전용): 변경 전 기준값. 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "커널과 노드 NIC"
uname -r
grep -E '^CONFIG_(NETKIT|BPF_SYSCALL|XDP_SOCKETS|NET_SCH_BPF)=' "/boot/config-$(uname -r)" || true
docker exec kind-worker ip -d link show eth0
# [예상 - 미검증] eth0 은 veth 다(kind 노드). 블로그의 VM NIC 드라이버 읽기와 다르다. 틀리면: kind 가 아닌 환경이다

step "상태 줄"
status_line 'Mode|DSR Dispatch Mode|Backend Selection|XDP Acceleration|Masquerading|Routing|Device Mode'
dbg kind-worker status | grep KubeProxyReplacement
# [예상 - 미검증] KubeProxyReplacement True, Mode SNAT, Backend Selection Random, XDP Acceleration Disabled 또는 줄 없음. 근거: client.go, 책 p161
# [예상 - 미검증] Masquerading 은 BPF, Routing 의 Host 는 BPF. 근거: values.yaml 의 bpf.masquerade 와 native routing. 블로그 단일 노드(IPTables, Legacy)와 다르다. 틀리면: cilium config view

step "Helm 값 (원복 기준)"
helm -n kube-system list
helm -n kube-system get values cilium
# [예상 - 미검증] localRedirectPolicies, loadBalancer.acceleration, loadBalancer.algorithm 이 없다
