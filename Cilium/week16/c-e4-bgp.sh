#!/usr/bin/env bash
# LAB-16C-E4 (읽기 전용): BGP 자원과 Graceful Restart. 선행: c-e0. BGP 를 켜지 않아 빈 결과가 정상이다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl get ciliumbgpclusterconfig,ciliumbgppeerconfig,ciliumbgpnodeconfig 2>&1 | head -n 20
kubectl get ciliumbgppeerconfig -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.gracefulRestart}{"\n"}{end}' 2>&1 || true
cilium bgp peers 2>&1 | head -n 20 || true
# [예상 - 미검증] 자원 없음, peers 는 빈 결과나 BGP 비활성 오류
