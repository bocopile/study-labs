#!/usr/bin/env bash
# LAB-16C-E2 (읽기 전용): DNS 프록시와 DNS 규칙. 선행: c-e0
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --verbose | grep -i proxy || echo "proxy 줄 없음"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg fqdn names
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg fqdn cache list
policies="$(kubectl get cnp,ccnp -A -o json)"
grep -c -E 'toFQDNs|matchPattern|matchName' <<<"$policies" || true
