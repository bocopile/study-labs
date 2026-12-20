#!/usr/bin/env bash
# LAB-16C-E4 (읽기 전용): BGP 자원과 Graceful Restart. 선행: c-e0. BGP 를 켜지 않아 빈 결과가 정상이다
# 자원 종류가 없다는 오류가 나도 중단하지 않고 그 출력을 그대로 보인다(빈 결과와 오류를 구분해서 읽는다)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
out="$(kubectl get ciliumbgpclusterconfig,ciliumbgppeerconfig,ciliumbgpnodeconfig 2>&1)" || echo "(조회가 실패했다. 자원 종류가 없다는 오류면 BGP CRD 가 없는 설치다)"
head -n 20 <<<"$out"
kubectl get ciliumbgppeerconfig -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.gracefulRestart}{"\n"}{end}' 2>&1 || true
peers="$(cilium bgp peers 2>&1 || true)"
head -n 20 <<<"$peers"
