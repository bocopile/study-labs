#!/usr/bin/env bash
# 블로그에 없는 확인 (쓰기: L2 정책): 광고 뒤 클러스터 밖 요청이 성공하는가? 선행: e3
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "L2 정책 적용"
owned_apply -f "$M/l2policy.yaml"
wait_for 60 sh -c "kubectl -n kube-system get lease -o name | grep -q l2announce-$NS" || die "Lease 가 생기지 않았다. 에이전트 로그의 l2 줄을 본다"
kubectl -n kube-system get lease | grep l2announce
# [예상 - 미검증] Service 마다 Lease 하나, holder 는 worker. 근거: 책 p206. Lease 이름 형식은 버전에 따라 다를 수 있다

step "클러스터 밖에서 요청"
ip="$(svc_ip cilium-ingress-basic-ingress)"
outside_curl "http://$ip/details/1"
outside_curl "http://$ip/"
# [예상 - 미검증] code=200. 근거: L2 광고가 응답 노드를 정한다. 틀리면: Lease holder, ARP(docker 컨테이너의 ip neigh), Envoy(cilium status) 순으로 본다
