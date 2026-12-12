#!/usr/bin/env bash
# LAB-16-E2 (클러스터를 바꾸지 않는다. helm 렌더만): preflight 객체와 upgradeCompatibility 의 차이
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_vm
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
render() { helm template "${CHART[@]}" --version "$TO_VERSION" -n kube-system "$@"; }

step "preflight"
render --set preflight.enabled=true --set agent=false --set operator.enabled=false > "$t/pf.yaml"
grep -n "^kind: \|name: cilium-pre-flight\|touch /tmp/ready\|validate-cnp" "$t/pf.yaml"
render --set preflight.enabled=true --set preflight.validateCNPs=false --set agent=false --set operator.enabled=false > "$t/pf-nocnp.yaml"
grep -n "^kind: \|name: cilium-pre-flight" "$t/pf-nocnp.yaml"
# [예상 - 미검증] 첫 렌더에 DaemonSet 과 Deployment, 둘째는 Deployment 없음
step "upgradeCompatibility"
render > "$t/default.yaml"
render --set upgradeCompatibility=1.9 > "$t/compat.yaml"
diff "$t/default.yaml" "$t/compat.yaml" | grep -n "dnsproxy-enable-transparent-mode\|enable-bpf-masquerade"
# [예상 - 미검증] dnsproxy-enable-transparent-mode true -> false, enable-bpf-masquerade 는 1.9 렌더에만
