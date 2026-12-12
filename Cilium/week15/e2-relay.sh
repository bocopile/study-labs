#!/usr/bin/env bash
# LAB-15-E2 (쓰기: Relay 를 켠다). 선행: common/kind/up.sh week15. 끄기는 cleanup.sh
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "켜기 전"
cilium status
kubectl -n kube-system get deploy hubble-relay 2>&1 || true
step "Relay 켜기"
relay_on
kubectl -n kube-system get deploy hubble-relay
step "에이전트 안의 hubble 로 Relay 서비스에 붙기 (블로그 방식)"
relay="$(kubectl -n kube-system get svc hubble-relay -o jsonpath='{.spec.clusterIP}:{.spec.ports[0].port}')"
agent_exec hubble status --server "$relay" || echo "연결 실패(관찰값)"
step "port-forward 와 hubble CLI (책 p307 방식)"
relay_forward
hubble status
hubble list nodes
