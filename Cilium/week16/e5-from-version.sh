#!/usr/bin/env bash
# LAB-16-E5 (읽기 전용): 1.19.11 이 설치됐는가.
# 선행: CILIUM_VERSION=1.19.11 common/kind/up.sh week16  (블로그의 새 VM 대신 새 kind 클러스터)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
cilium status --wait --wait-duration 10m
cilium version
kubectl version
helm list -n kube-system --filter cilium
# [예상 - 미검증] status OK, 에이전트 1.19.11. 틀리면: 설치 실패(원인 불명)로 적고 출력을 남긴다. 호환 원인이 확인될 때만 '설치 실패(호환)'
[[ "$(agent_version)" == "$FROM_VERSION" ]] || die "설치 버전이 $FROM_VERSION 이 아니다: $(agent_version)"
