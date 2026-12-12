#!/usr/bin/env bash
# LAB-16 정리 (삭제): 실습 네임스페이스와 남은 preflight 객체. 버전이 섞인 클러스터는 common/kind/down.sh 로 버린다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
owned_delete ns "$NS"
helm template "${CHART[@]}" --version "$TO_VERSION" -n kube-system --set preflight.enabled=true --set agent=false \
  --set operator.enabled=false | owned_delete -f -
kubectl -n kube-system get ds,deploy
