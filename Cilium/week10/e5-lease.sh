#!/usr/bin/env bash
# LAB-10-E5 (읽기 전용): Lease, holder, 에이전트의 L2 상태. 선행: e4
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

holder="$(lease_holder)"
[[ -n "$holder" ]] || die "Lease 가 없다. e4 를 먼저 한다"
echo "holder=$holder"
kubectl -n kube-system get lease -o name | grep l2announce
kubectl -n kube-system get lease -o yaml | grep -E 'holderIdentity|leaseDurationSeconds|leaseTransitions'
docker exec "$holder" ip -br link
step "holder 노드의 에이전트 (L2 항목은 holder 에만 있다)"
pod="$(agent_on "$holder")"
kubectl -n kube-system exec "$pod" -c cilium-agent -- cilium-dbg shell -- db/show l2-announce
kubectl -n kube-system exec "$pod" -c cilium-agent -- cilium-dbg shell -- db/show devices
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'k8s-client-(qps|burst)' || echo "k8s-client 키 없음"
kubectl -n kube-system logs "$pod" -c cilium-agent | grep -i -E 'l2|client-side throttling' | tail -n 20 || true
# [예상 - 미검증] Lease 이름은 cilium-l2announce-default.httpd 또는 -default-httpd(어느 쪽인지 기록), leaseDurationSeconds 15, l2-announce 에 VIP 와 eth0 한 줄, devices 의 eth0 Selected=true
# 근거: 책 p206, v1.20.5 소스와 문서 예시(서로 형식이 다르다). 틀리면: 정책의 interfaces 와 devices 설정
