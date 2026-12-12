#!/usr/bin/env bash
# LAB-11-E3 (읽기 전용): 제외 CIDR 필드 철자. 선행: e6 이 Egress Gateway 를 켠 뒤이거나 CRD 가 있는 상태
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

step "CRD 스키마"
if ! kubectl get crd ciliumegressgatewaypolicies.cilium.io >/dev/null 2>&1; then
  die "CRD 가 없다. e6 을 먼저 실행해 Egress Gateway 를 켠 상태에서 다시 한다"
fi
kubectl explain cegp.spec >/dev/null && echo explain-ok
kubectl explain cegp.spec | grep -i cidr
# [예상 - 미검증] explain-ok, excludedCIDRs 가 있고 excludeCIDRs 는 없다. 근거: cegp_types.go(v1.20.5).
# 틀리면: 이 환경의 CRD 가 소스 읽기와 다르다
