#!/usr/bin/env bash
# LAB-10-E8 (읽기 전용): bgp peers 열, 광고 경로, 요청 성공. 선행: e7
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

frr_ip="$(node_ip w10-frr)"; vip="$(svc_ip httpd-bgp)"
cilium version
cilium bgp peers
cilium bgp routes advertised ipv4 unicast peer "$frr_ip"
kubectl -n kube-system exec "$(agent_on kind-worker)" -c cilium-agent -- cilium-dbg bgp peers
# [예상 - 미검증] cilium bgp peers 는 9열(Node ... Advertised), cilium-dbg 는 deprecated 안내와 8열. 근거: v1.20.5 문서 예시와 CLI 소스. 틀리면: 책 p220 의 6열인지 대조한다

step "FRR 가 받은 경로"
docker exec w10-frr vtysh -c 'show bgp ipv4 unicast' -c 'show ip route bgp'
step "경로를 받은 곳에서 요청 (광고와 요청 성공은 따로)"
docker run --rm --network container:w10-frr "$NETSHOOT" curl -m 5 -s -o /dev/null -w 'http=%{http_code}\n' "http://$vip" || echo "exit=$?"
# [예상 - 미검증] $vip/32 가 worker 를 next hop 으로 보이고 http=200. 근거: 책 p221~. 틀리면: 경로는 있는데 실패하면 엔드포인트와 datapath 를 본다
