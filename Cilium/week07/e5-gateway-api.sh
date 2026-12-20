#!/usr/bin/env bash
# LAB-07-E5 (쓰기, 환경 B·D): 선행 상태를 맞추고 Gateway API CRD 7종 설치 후 활성화한다. 선행: common/kind/up.sh week07
# CRD 는 raw.githubusercontent.com 에서 받는다(환경 D). CRD 와 Helm 값은 cleanup.sh 가 되돌리지 않고 common/kind/down.sh 로만 없어진다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b

step "선행 상태 (앞 글 실습을 안 했어도 여기서 만든다)"
ensure_app
ensure_pool
helm -n kube-system get values cilium
grep -q 'enable-l2-announcements.*true' <(cilium config view) || set_values --set l2announcements.enabled=true

step "CRD (버전 고정: Cilium 1.20.5 문서의 gateway_api_version)"
GWAPI=v1.6.3
BASE=https://raw.githubusercontent.com/kubernetes-sigs/gateway-api/$GWAPI/config/crd/standard
for f in gatewayclasses gateways httproutes grpcroutes backendtlspolicies referencegrants tlsroutes; do
  kubectl apply --server-side -f "$BASE/gateway.networking.k8s.io_$f.yaml"
  kubectl wait --for=condition=Established --timeout=60s "crd/$f.gateway.networking.k8s.io"
done

step "활성화"
set_values --set gatewayAPI.enabled=true
wait_for 60 kubectl get gatewayclass cilium || die "GatewayClass cilium 이 없다"
kubectl wait --for=condition=Accepted gatewayclass/cilium --timeout=120s
kubectl get gatewayclass
kubectl -n kube-system logs deploy/cilium-operator | grep -c 'Required GatewayAPI resources are not found' || true
