#!/usr/bin/env bash
# LAB-16-E2 (클러스터를 바꾸지 않는다. helm 렌더만): preflight 객체와 upgradeCompatibility 의 차이
# 차트를 helm.cilium.io 에서 받아 로컬에서 렌더한다(외부 접속). 클러스터에는 아무것도 쓰지 않는다. 종료 코드는 렌더가 성공하면 0 이다(diff 가 차이를 찾아도 0)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_vm
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
render() { helm template "${CHART[@]}" --version "$TO_VERSION" -n kube-system "$@"; }

step "preflight"
render --set preflight.enabled=true --set agent=false --set operator.enabled=false >"$t/pf.yaml"
grep -n "^kind: \|name: cilium-pre-flight\|touch /tmp/ready\|validate-cnp" "$t/pf.yaml"
render --set preflight.enabled=true --set preflight.validateCNPs=false --set agent=false --set operator.enabled=false >"$t/pf-nocnp.yaml"
grep -n "^kind: \|name: cilium-pre-flight" "$t/pf-nocnp.yaml"

step "upgradeCompatibility (ConfigMap 만 렌더. 전체 렌더에는 매번 달라지는 인증서가 들어 있다)"
cm() { render --show-only templates/cilium-configmap.yaml "$@"; }
cm >"$t/default.yaml"
cm --set upgradeCompatibility=1.9 >"$t/compat-1.9.yaml"
cm --set upgradeCompatibility=1.19 >"$t/compat-1.19.yaml"
echo "== 기본 대 1.9: 차이 나는 두 키"
diff "$t/default.yaml" "$t/compat-1.9.yaml" >"$t/diff-1.9.txt" || true
grep -n "dnsproxy-enable-transparent-mode\|enable-bpf-masquerade" "$t/diff-1.9.txt" || echo "(두 키가 차이에 없다)"
echo "== 기본 대 1.19: 차이 나는 줄 수(0 이면 이 차트에서 1.19 는 값을 비운 것과 같은 렌더)"
diff "$t/default.yaml" "$t/compat-1.19.yaml" >"$t/diff-1.19.txt" || true
grep -c '^[<>]' "$t/diff-1.19.txt" || true
