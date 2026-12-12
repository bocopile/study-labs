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
# [예상 - 미검증] pod-a 의 default via 가 cilium_host 의 inet 주소와 같고 두 장치는 veth 이며 서로를 @ 로 가리킨다.
# 근거: 책 p76, p78, netlink.go setupBaseDevice. 틀리면: 다음 홉이나 장치 종류가 다르다(원인은 가르지 않는다)
# [예상 - 미검증] 터널 모드라 default 경로에 mtu 속성이 있고 eth0 장치 MTU 보다 50 작다(기반 1500 이면 1450). 값은 kind 네트워크 MTU 에 따른다.
# 근거: pkg/mtu/mtu.go getRouteMTU. 틀리면: 두 값이 같거나 속성이 없으면 값을 그대로 기록한다
