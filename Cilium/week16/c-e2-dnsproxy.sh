#!/usr/bin/env bash
# LAB-16C-E2 (읽기 전용): DNS 프록시와 DNS 규칙. 선행: c-e0
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --verbose | grep -i proxy
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg fqdn names
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg fqdn cache list
kubectl get cnp,ccnp -A -o json | grep -c -E 'toFQDNs|matchPattern|matchName' || true
# [예상 - 미검증] Proxy Status OK, DNS 정책이 없으면 비어 있고 0. e3 의 web-l7 정책은 DNS 규칙이 아니다
