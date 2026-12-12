#!/usr/bin/env bash
# LAB-03-E5 (쓰기: Hubble Relay 를 켠다): policy-verdict, to-proxy, http-request 줄. 선행: e4
source "$(dirname "$0")/../../common/kind/lib.sh"
LAB_OWNER=cilium-w03-kind
record "$0" "$@"
require_context

step "Relay 켜기"
lab_change_helm hubble cilium hubble enable
cilium status --wait
cilium hubble port-forward >/dev/null 2>&1 &
pf=$!
trap 'kill "$pf" 2>/dev/null || true' EXIT
for _ in $(seq 30); do hubble status >/dev/null 2>&1 && break; sleep 1; done
hubble status

step "요청을 만들고 흐름 보기"
kubectl exec netshoot-client -- curl --max-time 3 -s -o /dev/null http://nginx-service/index.html
kubectl exec netshoot-client -- curl --max-time 3 -s -o /dev/null http://nginx-service/50x.html
hubble observe -t policy-verdict --last 20
hubble observe --from-pod default/netshoot-client --last 20
hubble observe --verdict DROPPED --last 20
# [예상 - 미검증] policy-verdict, to-proxy, http-request 줄. 파드가 다른 노드라 to-overlay 도 나올 수 있다(블로그의 단일 노드 예상과 다름)
# 되돌리기: week03/extra/cleanup.sh
