#!/usr/bin/env bash
# LAB-10-E2 (쓰기): L2 Announcements 켜고 풀, httpd, Service 생성. 정책은 아직 없다. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "변경 전 값"
cilium config view | grep -i -E 'l2|k8s-client' || echo "(해당 키 없음)"
kubectl get ciliumbgpclusterconfig 2>/dev/null | grep -q . && die "BGP 자원이 있다. L2 와 BGP 는 따로 한다. cleanup.sh 또는 클러스터 재생성"

step "적용"
set_values l2 --set l2announcements.enabled=true
apply_pool l2-pool "$(l2_pool_cidr)" l2
owned_apply -n default -f "$M/app.yaml" -f "$M/service-l2.yaml"
kubectl -n default rollout status deployment/httpd --timeout=180s
wait_for 60 has_svc_ip httpd || die "EXTERNAL-IP 가 없다"
kubectl -n default get svc httpd
kubectl -n default get pod -l app=httpd -o wide
# [예상 - 미검증] EXTERNAL-IP 가 풀 안의 주소. 근거: 책 p203~p205. 틀리면: 풀의 serviceSelector
