#!/usr/bin/env bash
# LAB-09-E2 (읽기 전용): 정책 기본 범위, 캐시 TTL, 기본 global 네임스페이스. 선행: week09/up.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh

for c in $CLUSTERS; do
  step "$c"
  kn "$c" get configmap cilium-config -o yaml |
    grep -E 'policy-default-local-cluster|clustermesh-cache-ttl|clustermesh-default-global-namespace|max-connected-clusters'
  # [예상 - 미검증] policy-default-local-cluster "true", clustermesh-cache-ttl "0s",
  # clustermesh-default-global-namespace "true", max-connected-clusters "255".
  # 근거: 차트 1.20.5 helm template 렌더 확인. 틀리면: cilium-cli 가 다른 값을 넣었는지 helm get values 로 본다
done
