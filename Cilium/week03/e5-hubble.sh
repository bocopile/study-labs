#!/usr/bin/env bash
# LAB-03-E5 (쓰기: Hubble Relay 를 켠다): 허용, 거부, 프록시 경유 흐름. 선행: e4
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
step() { printf '\n== %s\n' "$*"; }

step "Relay 켜기"
lab_change_helm hubble cilium hubble enable
cilium status --wait
cilium hubble port-forward >/dev/null 2>&1 &
pf=$!
trap 'kill "$pf" 2>/dev/null || true' EXIT
for _ in $(seq 30); do hubble status >/dev/null 2>&1 && break; sleep 1; done
hubble status

step "요청을 만들고 흐름 보기"
lab_kube -n default exec netshoot-client -- curl --max-time 3 -s -o /dev/null http://nginx-service/index.html
lab_kube -n default exec netshoot-client -- curl --max-time 3 -s -o /dev/null http://nginx-service/50x.html
lab_kube -n default exec unauthorized-client -- curl --max-time 3 -s -o /dev/null http://nginx-service || echo "unauthorized-client exit=$?"
hubble observe -t policy-verdict --last 20
hubble observe --from-pod default/netshoot-client --last 20
hubble observe --verdict DROPPED --last 20
# [예상 - 미검증] policy-verdict, to-proxy, http-request 흐름이 보인다. 단일 노드라 to-overlay 는 없을 것으로 본다
# 되돌리기: week03/cleanup.sh
