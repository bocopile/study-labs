#!/usr/bin/env bash
# LAB-10-E6 (쓰기: 클라이언트의 ARP 항목 삭제): 같은 L2 클라이언트의 접근과 MAC. 선행: e4
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_env_b

holder="$(lease_holder)"; vip="$(svc_ip httpd)"
[[ -n "$holder" && -n "$vip" ]] || die "Lease 또는 EXTERNAL-IP 가 없다"
ensure_client
step "같은 L2 인가"
docker exec w10-client ip route get "$(node_ip "$holder")"
docker exec w10-client ip route get "$vip"
docker exec w10-client ping -c 2 "$(node_ip "$holder")"

step "ARP 순서와 요청"
docker exec w10-client sh -c "ip neigh del $vip dev eth0 2>/dev/null; timeout 15 tcpdump -i eth0 -n -c 2 arp and host $vip 2>&1 & p=\$!; sleep 2; curl -m 5 -sS -o /dev/null -w 'http=%{http_code}\n' http://$vip; echo exit=\$?; wait \$p; ip neigh show $vip"
echo "holder($holder) eth0 MAC: $(docker exec "$holder" cat /sys/class/net/eth0/address)"
