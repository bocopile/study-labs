#!/usr/bin/env bash
# LAB-13-E5 (삭제): 13주차가 만든 것만 지운다. E7 의 CA 와 인증서도 지운다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

for ns in "$NS_LAB" "$NS_BOOK"; do delete_ns "$ns"; done

if [[ -n "$(kubectl get ns cert-manager --ignore-not-found -o name)" ]]; then
  owned_require namespace cert-manager || die "cert-manager 네임스페이스 소유권 불일치"
  step "CA, 인증서, cert-manager"
  if kubectl get crd bundles.trust.cert-manager.io >/dev/null 2>&1; then
    owned_delete bundle public-ca-bundle internal-ca-bundle
  fi
  if kubectl get crd certificates.cert-manager.io >/dev/null 2>&1; then
    owned_delete -n cilium-secrets certificate cilium-io
    owned_delete clusterissuer internal-ca
  fi
  lab_restore_metadata tls-secrets
  remove_tls_chart trust-manager
  remove_tls_chart cert-manager
  delete_ns cert-manager
fi
kubectl get cnp -A
kubectl -n cilium-secrets get secret
# [예상 - 미검증] 정책과 이 실습의 secret 이 남지 않는다
