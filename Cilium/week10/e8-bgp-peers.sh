#!/usr/bin/env bash
# LAB-10-E8 (읽기 전용): bgp peers 열, 광고 경로, 요청 성공. 선행: e7
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_env_b
require_frr

frr_ip="$(node_ip w10-frr)"; vip="$(svc_ip httpd-bgp)"
cilium version
cilium bgp peers
cilium bgp routes advertised ipv4 unicast peer "$frr_ip"
kubectl -n kube-system exec "$(agent_on kind-worker)" -c cilium-agent -- cilium-dbg bgp peers

step "FRR 가 받은 경로"
docker exec w10-frr vtysh -c 'show bgp ipv4 unicast' -c 'show ip route bgp'
step "경로를 받은 곳에서 요청 (광고와 요청 성공은 따로)"
docker run --rm --label lab=cilium-w10 --network container:w10-frr "$NETSHOOT" curl -m 5 -s -o /dev/null -w 'http=%{http_code}\n' "http://$vip" || echo "exit=$?"
