#!/usr/bin/env bash
# LAB-16C-E1 (읽기 전용): Envoy 는 어디서 도는가. 선행: c-e0
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'external-envoy-proxy|enable-l7-proxy'
kubectl -n kube-system get ds
for d in cilium cilium-envoy; do kubectl -n kube-system get ds "$d" -o jsonpath='{.metadata.name}{" "}{.spec.updateStrategy.rollingUpdate.maxUnavailable}{" "}{.spec.template.spec.terminationGracePeriodSeconds}{"\n"}'; done
# [예상 - 미검증] external-envoy-proxy "true", 두 DaemonSet 모두 "2 1". 틀리면: helm get values
