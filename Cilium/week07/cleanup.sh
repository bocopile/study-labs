#!/usr/bin/env bash
# LAB-07-E11A, E11B (삭제): 인자 gateway 는 Gateway API 리소스만(E11B 첫 블록), 인자 없으면 w7, 풀, L2 정책까지. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

if owned_require namespace "$NS"; then
  if kubectl get crd httproutes.gateway.networking.k8s.io >/dev/null 2>&1; then
    owned_delete -n "$NS" httproute http-app-1 http-app-missing https-app-route-1 load-balancing-route redirect-demo
    owned_delete -n "$NS" gateway my-gateway tls-gateway
  fi
  owned_delete -n "$NS" secret demo-cert
  owned_delete -n "$NS" -f "https://raw.githubusercontent.com/cilium/cilium/v$CILIUM_VERSION/examples/kubernetes/gateway/echo-basic.yaml"
  [[ "${1:-}" == gateway ]] || owned_delete namespace "$NS"
fi
if [[ "${1:-}" != gateway ]]; then
  owned_delete ciliumloadbalancerippool lab-pool
  if kubectl get crd ciliuml2announcementpolicies.cilium.io >/dev/null 2>&1; then
    owned_delete ciliuml2announcementpolicy lab-l2
  fi
fi

step "남은 것"
kubectl get namespace "$NS" || true
kubectl get ciliumloadbalancerippool,ciliuml2announcementpolicy
kubectl -n cilium-secrets get secrets -l secretsync.cilium.io/owning-secret-namespace="$NS" || true
# [예상 - 미검증] 전체 정리 뒤 w7 은 NotFound, lab-pool 과 lab-l2 는 없다. Helm 값과 CRD 는 되돌리지 않는다(처음 상태는 클러스터 재생성)
