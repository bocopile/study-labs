#!/usr/bin/env bash
# LAB-07-E6 (쓰기, 환경 B·D): Gateway, HTTPRoute 두 개, 조건 세 가지. 선행: e5
# 주소 풀(e3 또는 e5)이 있어야 Gateway 가 주소를 받는다. L2 정책 lab-l2 도 여기서 적용한다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_lab_ns
require_pool
require_gatewayclass

step "적용"
owned_apply -n "$NS" -f "$M/gateway.yaml"
# 다중 노드 kind 에서는 L2 광고가 없으면 VM 에서도 주소에 닿지 않는다(블로그의 단일 노드와 다름)
owned_apply -f "$M/l2policy.yaml"
wait_for 90 programmed my-gateway || { kubectl -n "$NS" describe gateway my-gateway; die "PROGRAMMED=True 와 주소가 함께 충족되지 않음"; }

step "조건은 객체마다 따로"
kubectl get gatewayclass cilium -o jsonpath='{range .status.conditions[*]}{.type}={.status}{"\n"}{end}'
kubectl -n "$NS" get gateway my-gateway -o jsonpath='{range .status.conditions[*]}{.type}={.status} ({.reason}){"\n"}{end}'
kubectl -n "$NS" get gateway my-gateway -o jsonpath='{range .status.listeners[*]}{.name}{" attachedRoutes="}{.attachedRoutes}{"\n"}{end}'
for r in http-app-1 http-app-missing; do
  echo "-- $r"
  kubectl -n "$NS" get httproute "$r" -o jsonpath='{"generation="}{.metadata.generation}{"\n"}{range .status.parents[*].conditions[*]}{.type}={.status} ({.reason}) observed={.observedGeneration}{"\n"}{end}'
done

step "요청"
ip="$(gw_ip my-gateway)"
curl -s --max-time 5 -o /dev/null -D - "http://$ip/details/1" | grep -iE '^(HTTP/|server:)' || echo "details 요청 실패"
curl -s --max-time 5 -o /dev/null -w 'missing-backend http=%{http_code}\n' "http://$ip/missing" || true
outside_curl "http://$ip/details/1"
