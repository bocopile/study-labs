#!/usr/bin/env bash
# LAB-07-E2 (읽기 전용, 환경 B): Ingress 가 만든 객체와 이름. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_ingress

step "객체와 이름"
kubectl -n "$NS" get ingress basic-ingress
kubectl -n "$NS" get svc cilium-ingress-basic-ingress
kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=cilium-ingress-basic-ingress
kubectl get cec -A
kubectl get ccec -A
kubectl -n "$NS" get cec -o jsonpath='{range .items[*]}{.metadata.name}{" owner="}{.metadata.ownerReferences[*].kind}{"\n"}{end}'
kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=cilium-ingress-basic-ingress \
  -o jsonpath='{.items[*].endpoints[*].addresses}{" "}{.items[*].ports[*].port}{"\n"}'
