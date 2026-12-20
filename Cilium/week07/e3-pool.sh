#!/usr/bin/env bash
# LAB-07-E3 (쓰기: 풀 생성, 환경 B·D): 주소 배정과 외부 요청 성공은 따로다. 선행: e1
# 외부 요청은 kind 네트워크에 붙인 별도 컨테이너(netshoot)에서 보낸다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_ingress

step "적용 전"
docker network inspect kind -f '{{range .IPAM.Config}}{{println .Subnet}}{{end}}'
kubectl get ciliumloadbalancerippool
kubectl -n "$NS" get svc cilium-ingress-basic-ingress

step "풀 적용과 주소 배정"
ensure_pool
wait_for 60 has_svc_ip cilium-ingress-basic-ingress || die "60초 뒤에도 주소 없음. kubectl get ciliumloadbalancerippool -o yaml"
kubectl -n "$NS" get ingress basic-ingress
kubectl -n "$NS" get svc cilium-ingress-basic-ingress

step "L2 광고 전에 클러스터 밖에서 요청"
kubectl get ciliuml2announcementpolicy
outside_curl "http://$(svc_ip cilium-ingress-basic-ingress)/details/1"
