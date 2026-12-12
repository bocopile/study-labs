#!/usr/bin/env bash
# LAB-05-E6 (읽기 전용, ping 만 만든다): 같은 노드 ping 의 TTL 과 터널 장치 카운터. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_pods
a="$(pod_ip pod-a)"; b="$(pod_ip pod-b)"
lxc_b="$(host_if pod-b)"
[[ -n "$lxc_b" ]] || die "pod-b 의 노드 쪽 장치를 찾지 못했다"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

step "ping 전 cilium_vxlan 카운터"
onnode ip -s link show cilium_vxlan

step "pod-b 쪽 장치($lxc_b) 캡처를 켜고 ping"
in_node_netns timeout 30 tcpdump -lnvi "$lxc_b" -c 4 "icmp and host $a and host $b" >"$tmp/cap" 2>"$tmp/err" &
cap=$!
wait_line "$tmp/err" 'listening on' || die "tcpdump 가 시작하지 않았다: $(cat "$tmp/err")"
kubectl exec pod-a -- ping -c 2 "$b"
wait "$cap" || echo "캡처가 4개를 채우지 못하고 끝났다(30초 제한)"
cat "$tmp/cap" "$tmp/err"

step "ping 후 cilium_vxlan 카운터"
onnode ip -s link show cilium_vxlan
# [예상 - 미검증] 응답이 ttl=63(초기 TTL 64 가정). 근거: 책 p76, ipv4_dec_ttl. 틀리면: 값을 그대로 기록한다
# [예상 - 미검증] 카운터가 이 ping 때문에 늘지는 않는다. 장치 전체 카운터라 보조 관찰이고, 다른 노드의 트래픽(health 점검 등)이 섞이면 늘 수 있다.
# 근거: 책 p78. 틀리면: 섞인 트래픽을 먼저 본다(블로그의 단일 노드에서는 섞일 원격 노드가 없다)
# [예상 - 미검증] 캡처에 echo request 2, echo reply 2 가 터널 헤더 없이 보인다. 근거: 책 p79. 틀리면: pod-a 쪽 장치에서 다시 잡는다
