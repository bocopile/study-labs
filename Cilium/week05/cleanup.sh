#!/usr/bin/env bash
# LAB-05-E1 정리: E1이 만든 pod-a, pod-b 삭제와 잔여 상태 확인(소유 표시 cilium-w05가 있는 것만)
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context

owned_delete -n default pod pod-a pod-b
remaining="$(lab_kube -n default get pod pod-a pod-b --ignore-not-found -o name)"
[[ -z "$remaining" ]] || die "삭제되지 않은 Pod: $remaining"
echo 'pod-a, pod-b: NotFound'
