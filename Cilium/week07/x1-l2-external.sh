#!/usr/bin/env bash
# LAB-07-X1 (쓰기: L2 정책, 환경 B·D): 광고 뒤 클러스터 밖 요청이 성공하는가? 선행: e3
# 본문 1편의 "L2 정책을 적용해 ARP에 응답하기" 절이 e4 다음에 실행한다. 정책 lab-l2 는 cleanup.sh 의 인자 없는 실행(E11A)이 지운다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_ingress
require_pool
has_svc_ip cilium-ingress-basic-ingress || die "Ingress Service 에 주소가 없다. 먼저 week07/e3-pool.sh 를 실행한다"

step "L2 정책 적용"
owned_apply -f "$M/l2policy.yaml"
wait_for 60 sh -c "kubectl -n kube-system get lease -o name | grep -q l2announce-$NS" || die "Lease 가 생기지 않았다. 에이전트 로그의 l2 줄을 본다"
kubectl -n kube-system get lease | grep l2announce

step "클러스터 밖에서 요청"
ip="$(svc_ip cilium-ingress-basic-ingress)"
outside_curl "http://$ip/details/1"
outside_curl "http://$ip/"
