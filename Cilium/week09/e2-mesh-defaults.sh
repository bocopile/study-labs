#!/usr/bin/env bash
# LAB-09-E2 (읽기 전용): 정책 기본 범위, 캐시 TTL, 기본 global 네임스페이스, kube-proxy replacement 값. 선행: week09/up.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh

for c in $CLUSTERS; do
  step "$c"
  kn "$c" get configmap cilium-config -o yaml |
    grep -E 'policy-default-local-cluster|clustermesh-cache-ttl|clustermesh-default-global-namespace|max-connected-clusters|kube-proxy-replacement'
done
