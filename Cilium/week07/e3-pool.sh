#!/usr/bin/env bash
# LAB-07-E3 (쓰기: 풀 생성): 주소 배정과 외부 요청 성공은 따로다. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "적용 전"
docker network inspect kind -f '{{range .IPAM.Config}}{{println .Subnet}}{{end}}'
kubectl get ciliumloadbalancerippool
kubectl -n "$NS" get svc cilium-ingress-basic-ingress

step "풀 적용과 주소 배정"
ensure_pool
wait_for 60 has_svc_ip cilium-ingress-basic-ingress || die "60초 뒤에도 주소 없음. kubectl get ciliumloadbalancerippool -o yaml"
kubectl -n "$NS" get ingress basic-ingress
kubectl -n "$NS" get svc cilium-ingress-basic-ingress
# [예상 - 미검증] EXTERNAL-IP 가 풀 안의 주소이고 Ingress ADDRESS 가 같다. 근거: 책 p117, lbipam.go. 틀리면: 풀의 serviceSelector 와 기존 풀을 본다

step "L2 광고 전에 클러스터 밖에서 요청"
kubectl get ciliuml2announcementpolicy
outside_curl "http://$(svc_ip cilium-ingress-basic-ingress)/details/1"
# [예상 - 미검증] 정책이 없으면 code=000, exit=7 또는 28 (ARP 응답자가 없다). 근거: 주소 배정(LB IPAM)과 ARP 응답(L2 광고)은 다른 주체다. 틀리면: 200 이면 x1 을 이미 실행했는지 본다
