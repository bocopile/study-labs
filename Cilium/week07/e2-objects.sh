#!/usr/bin/env bash
# LAB-07-E2 (읽기 전용): Ingress 가 만든 객체와 이름. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "객체와 이름"
kubectl -n "$NS" get ingress basic-ingress
kubectl -n "$NS" get svc cilium-ingress-basic-ingress
kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=cilium-ingress-basic-ingress
kubectl get cec -A
kubectl get ccec -A
kubectl -n "$NS" get cec -o jsonpath='{range .items[*]}{.metadata.name}{" owner="}{.metadata.ownerReferences[*].kind}{"\n"}{end}'
kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=cilium-ingress-basic-ingress \
  -o jsonpath='{.items[*].endpoints[*].addresses}{" "}{.items[*].ports[*].port}{"\n"}'
# [예상 - 미검증] Service, EndpointSlice 이름은 cilium-ingress-basic-ingress, CEC 는 cilium-ingress-w7-basic-ingress, owner 는 Ingress. 근거: dedicated_ingress.go. 틀리면: loadbalancerMode 가 shared 인지 본다
# [예상 - 미검증] EndpointSlice 에 192.192.192.192 와 9999. 근거: dedicated_ingress.go 의 dummy 주석
