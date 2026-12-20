#!/usr/bin/env bash
# LAB-09-E9 (정리, 삭제): e5, e7 이 만든 리소스만 지운다. 메시 설정과 클러스터는 week09/down.sh 로 없앤다
# owned_delete 는 소유 표시(study-labs.dev/owner)가 이 실습이고 UID 와 resourceVersion 이 조회 때와 같을 때만 지운다
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh
M="$W09/manifests"
for c in $CLUSTERS; do
  LAB_KUBE_CONTEXT="kind-$c" owned_delete -n default -f "$M/frontend-policy.yaml" -f "$M/nginx-policy.yaml" -f "$M/frontend-pod.yaml" \
    -f "$M/test-client.yaml" -f "$M/global-service.yaml"
  k "$c" -n default get deploy,pod,svc,cnp
done
