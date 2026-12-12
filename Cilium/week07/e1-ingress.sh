#!/usr/bin/env bash
# LAB-07-E1 (쓰기): Ingress 컨트롤러와 L2 광고를 켜고 Bookinfo 와 Ingress 를 적용한다. 선행: common/kind/up.sh week07
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "사전 상태"
cilium status
kubectl -n kube-system get ds cilium-envoy

step "Ingress(dedicated)와 L2 광고 켜기"
set_values --set ingressController.enabled=true --set ingressController.loadbalancerMode=dedicated \
  --set l2announcements.enabled=true

step "Bookinfo 와 Ingress"
ensure_app
owned_apply -n "$NS" -f "$M/ingress.yaml"
wait_for 60 kubectl -n "$NS" get svc cilium-ingress-basic-ingress || die "Ingress 용 Service 가 생기지 않았다. operator 로그를 본다"
kubectl -n "$NS" get ingress,svc
