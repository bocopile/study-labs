#!/usr/bin/env bash
# LAB-13-E7 (쓰기, 환경 B·D, 책 p282~290): TLS 인터셉션. CA 와 인증서는 클러스터 안에서 cert-manager 가 지금 만든다.
# 선행: common/kind/up.sh week13 (values 의 tls.secretSync.enabled=false), e6 (test 파드와 별개). 외부 접속 필요
# 시험용 CA, 인증서, 키는 이 클러스터 안의 Secret 에만 둔다. Secret 값은 출력하지 않고 키 이름만 본다.
# 손으로 kubectl get secret -o yaml 을 실행하거나 그 출력을 로그, 이슈, 블로그에 붙이지 않는다. 이 CA 를 Mac 이나 VM 의 신뢰 저장소에 설치하지 않는다.
# 끝나면 cleanup.sh(LAB-13-E5)가 CA, 인증서, cert-manager 를 지운다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_tls_direct

step "cert-manager, trust-manager (버전 고정, 책 저장소 02-cert-trust-manager.sh)"
kubectl get ns cilium-secrets >/dev/null || die "cilium-secrets 네임스페이스가 없다"
kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.policy-secrets-namespace}{"\n"}'
owned_namespace cert-manager
tls_chart cert-manager oci://quay.io/jetstack/charts/cert-manager v1.19.0   --set crds.enabled=true --set 'extraArgs[0]=--enable-certificate-owner-ref=true'
tls_chart trust-manager oci://quay.io/jetstack/charts/trust-manager v0.20.2   --set secretTargets.enabled=true --set 'secretTargets.authorizedSecrets[0]=public-ca-bundle'

step "공개 CA 묶음, 내부 CA, cilium.io 인증서"
lab_change_metadata tls-secrets ns cilium-secrets labels secrets-namespace true
owned_apply -f "$M/public-ca-bundle.yaml" -f "$M/internal-ca.yaml"
kubectl -n cert-manager wait --for=condition=Ready certificate/root --timeout=120s
owned_apply -f "$M/cilium-io-cert.yaml" -f "$M/internal-ca-bundle.yaml"
kubectl -n cilium-secrets wait --for=condition=Ready certificate/cilium-io --timeout=120s
kubectl wait --for=condition=Synced bundle/public-ca-bundle bundle/internal-ca-bundle --timeout=120s
# 값은 evidence 에 남기지 않고 키 이름만 본다
kubectl -n cilium-secrets get secret public-ca-bundle cilium-io-cert -o json | jq -r '.items[] | .metadata.name + ": " + (.data | keys | join(", "))'

step "내부 CA 만 믿는 tls-test 파드 (E6 의 test 파드와 라벨을 나눈다)"
ensure_ns "$NS_BOOK"
owned_delete -n "$NS_BOOK" cnp
require_no_foreign_cnp "$NS_BOOK"
owned_delete -n "$NS_BOOK" pod tls-test
# 책의 파드와 정책은 둘 다 라벨 app.kubernetes.io/name=test 를 쓴다. E6 의 test 파드가 이 정책(TLS 인터셉션)을 받지 않도록 tls-test 로 바꾼다
sed -e 's/^  name: test$/  name: tls-test/' -e 's#app.kubernetes.io/name: test$#app.kubernetes.io/name: tls-test#' "$M/tls-test-pod.yaml" | owned_apply -n "$NS_BOOK" -f -
kubectl -n "$NS_BOOK" wait --for=condition=Ready pod/tls-test --timeout=180s

step "TLS 정책 (선택자를 tls-test 로 바꾼 사본)"
sed 's#app.kubernetes.io/name: test$#app.kubernetes.io/name: tls-test#' "$M/policy.yaml" | owned_apply -n "$NS_BOOK" -f -
kubectl -n "$NS_BOOK" wait --for=condition=Valid cnp/client --timeout=60s
expect_code 403 "GET https://cilium.io/ (경로 불일치, 인증서 오류 없이)" "$NS_BOOK" tls-test https://cilium.io/
expect_code '200|301|302|308' "GET https://cilium.io/blog/" "$NS_BOOK" tls-test https://cilium.io/blog/
kubectl -n "$NS_BOOK" exec tls-test -- sh -c 'curl -sv -o /dev/null -m5 https://cilium.io/blog/ 2>&1 | grep -i "issuer:"'
rc=0; kubectl -n "$NS_BOOK" exec tls-test -- curl -sS -m5 -o /dev/null https://example.com || rc=$?
echo "https://example.com curl 종료 코드=$rc (기대 60: 인증서 이름 불일치)"
[[ $rc -eq 60 ]] || TABLE_FAIL=$((TABLE_FAIL + 1))
expect_code 403 "-k https://example.com (Envoy 거부)" "$NS_BOOK" tls-test -k https://example.com
owned_delete -n "$NS_BOOK" cnp client
warn_secret_in_evidence
verdict
