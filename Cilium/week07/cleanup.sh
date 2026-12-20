#!/usr/bin/env bash
# LAB-07-E11A, E11B 정리 (삭제, 환경 B). 인자 없음(E11A)은 w7, 풀 lab-pool, L2 정책 lab-l2 까지, 인자 gateway(E11B)는 Gateway API 리소스와 TLS Secret, echo 앱만 지운다.
# 지우는 것은 소유 표시(study-labs.dev/owner=cilium-w07)가 있고 조회한 UID와 resourceVersion이 같은 객체뿐이다.
# 본문에서 kubectl 로 직접 만든 객체는 소유 표시가 없어 건너뛴다. 그때는 클러스터를 지우는 common/kind/down.sh 를 쓴다.
# 이 스크립트가 되돌리지 않는 것: Helm 값(ingressController, l2announcements, gatewayAPI), Gateway API CRD 7종, cilium-secrets 안의 복사본(원본 Secret 삭제 뒤 오퍼레이터가 정리).
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
mode="${1:-all}"
[[ "$mode" == all || "$mode" == gateway ]] || die "인자는 없거나 gateway 다"

if owned_require namespace "$NS"; then
  if kubectl get crd httproutes.gateway.networking.k8s.io >/dev/null 2>&1; then
    owned_delete -n "$NS" httproute http-app-1 http-app-missing https-app-route-1 load-balancing-route redirect-demo
    owned_delete -n "$NS" gateway my-gateway tls-gateway
  fi
  owned_delete -n "$NS" secret demo-cert
  # echo-basic.yaml 이 만드는 이름(Cilium v1.20.5 examples/kubernetes/gateway/echo-basic.yaml). 내려받지 않고 이름으로 지운다
  owned_delete -n "$NS" deployment echo-1 echo-2
  owned_delete -n "$NS" service echo-1 echo-2
  [[ "$mode" == gateway ]] || owned_delete namespace "$NS"
fi
if [[ "$mode" == all ]]; then
  owned_delete ciliumloadbalancerippool lab-pool
  if kubectl get crd ciliuml2announcementpolicies.cilium.io >/dev/null 2>&1; then
    owned_delete ciliuml2announcementpolicy lab-l2
  fi
fi

step "남은 것"
kubectl get namespace "$NS" || true
kubectl get ciliumloadbalancerippool,ciliuml2announcementpolicy
kubectl -n cilium-secrets get secrets -l secretsync.cilium.io/owning-secret-namespace="$NS" || true
echo "클러스터 전체 정리는 common/kind/down.sh"
