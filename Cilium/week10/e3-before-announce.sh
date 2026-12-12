#!/usr/bin/env bash
# LAB-10-E3 (읽기 전용, 클라이언트 컨테이너 생성): 광고 전에는 무엇이 보이나? 선행: e2
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "주소는 있고 광고는 없다"
kubectl get ciliuml2announcementpolicy
kubectl -n default get svc httpd
kubectl -n kube-system get lease -o name | grep l2announce || echo "l2announce Lease 없음"
# [예상 - 미검증] 정책 없음, EXTERNAL-IP 있음, Lease 없음. 근거: 책 p205~p206. 틀리면: e4 를 이미 실행했다
has_svc_ip httpd || die "EXTERNAL-IP 가 <pending>"

step "광고 전 클라이언트 요청"
ensure_client
client_curl "http://$(svc_ip httpd)"
# [예상 - 미검증] code=000, exit=7 또는 28. ARP 응답자가 없으면 curl 은 시간 초과보다 먼저 7(No route to host)로 끝날 수 있다
