#!/usr/bin/env bash
# LAB-03-E6 (삭제): e3~e5 가 만든 것만 지운다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/../../common/kind/lib.sh"
LAB_OWNER=cilium-w03-kind
record "$0" "$@"
require_context
M="$(cd "$(dirname "$0")" && pwd)/manifests"

owned_delete -n default cnp policy
owned_delete -n default -f "$M/unauthorized-client.yaml" -f "$M/nginx-service.yaml" \
  -f "$M/netshoot-client-pod.yaml" -f "$M/nginx-deployment.yaml" --ignore-not-found
lab_restore_helm hubble
kubectl -n default get deployment,pod,service,cnp
# [예상 - 미검증] 기본 kubernetes 서비스만 남는다
