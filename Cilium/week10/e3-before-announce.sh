#!/usr/bin/env bash
# LAB-10-E3 (읽기 전용, 클라이언트 컨테이너 생성): 광고 전에는 무엇이 보이나? 선행: e2
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_env_b

step "주소는 있고 광고는 없다"
kubectl get ciliuml2announcementpolicy
kubectl -n default get svc httpd
kubectl -n kube-system get lease -o name | grep l2announce || echo "l2announce Lease 없음"
has_svc_ip httpd || die "EXTERNAL-IP 가 <pending>"

step "광고 전 클라이언트 요청"
ensure_client
client_curl "http://$(svc_ip httpd)"
