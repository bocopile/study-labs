#!/usr/bin/env bash
# 16주차 3편 선행 상태 확인 (읽기 전용)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl config current-context
cilium status --wait | head -n 20
owned_require ns "$NS" || echo "w16 실습 네임스페이스 없음"
