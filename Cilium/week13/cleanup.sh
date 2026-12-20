#!/usr/bin/env bash
# LAB-13-E5 (삭제, 환경 B): 13주차가 만든 것만 지운다. E7 의 CA 와 인증서도 지운다. 클러스터는 common/kind/down.sh
# 지우는 것은 소유 표시(study-labs.dev/owner=cilium-w13)가 있고 조회한 UID 와 resourceVersion 이 같은 객체뿐이다.
# 본문의 손 명령으로 만든 객체는 소유 표시가 없어 건너뛴다. 그때는 클러스터를 지우는 common/kind/down.sh 를 쓴다.
# 되돌리지 않는 것: Helm 값(values.yaml 이 정한 tls.secretSync.enabled=false 등). 클러스터를 지워야 사라진다.
# 설정이 어긋난 클러스터도 지울 수 있게 require_context 만 부른다(7주차 cleanup.sh 와 같다).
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
step "남은 것 (이름만, 값은 출력하지 않는다)"
kubectl get cnp -A
kubectl -n cilium-secrets get secret -o name
kubectl -n cert-manager get secret -o name 2>/dev/null || true
warn_secret_in_evidence
echo "클러스터 전체 정리는 common/kind/down.sh"
