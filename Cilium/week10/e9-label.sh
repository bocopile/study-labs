#!/usr/bin/env bash
# LAB-10-E9 (쓰기: 라벨 변경 후 원복): Advertisement 라벨 불일치. 선행: e7
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

frr_ip="$(node_ip w10-frr)"; vip="$(svc_ip httpd-bgp)"
has_route() { docker exec w10-frr vtysh -c 'show ip route bgp' | grep -q "$vip/32"; }
has_route || die "변경 전에 $vip/32 경로가 없다"
orig="$(kubectl get ciliumbgpadvertisement bgp-advertisement -o jsonpath='{.metadata.labels.advertise}')"
echo "원래 라벨 advertise=$orig"
owned_require ciliumbgpadvertisement bgp-advertisement
trap 'lab_restore_metadata advertisement' EXIT
lab_change_metadata advertisement ciliumbgpadvertisement bgp-advertisement labels advertise bgp-x
gone() { ! has_route; }
start=$SECONDS
wait_for 60 gone && echo "경로 철회 관찰: 약 $((SECONDS - start))초 이내" || echo "60초 안에 철회가 관찰되지 않음"
cilium bgp routes advertised ipv4 unicast peer "$frr_ip"
cilium bgp peers
kubectl get ciliumbgpnodeconfig -o yaml | grep -i -A3 conditions | head -n 20 || true
kubectl get events -A --sort-by=.lastTimestamp | tail -n 10
# [예상 - 미검증] 없음. 문서와 책에 서술이 없다. 관찰값을 그대로 기록한다
