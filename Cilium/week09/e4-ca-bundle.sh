#!/usr/bin/env bash
# LAB-09-E4 (쓰기, 새 ID): CA 번들을 배포하면 메시가 붙나? 선행: e3
# 공개 인증서(ca.crt)만 읽는다. 개인 키는 꺼내지 않는다. CONNECTIVITY=1 이면 쌍별 connectivity test 도 돈다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

step "클러스터별 cilium-ca 공개 인증서 모으기"
# 출처: github.com/isovalent/cilium-up-and-running chapter09/04-write-ca-bundle.sh @ a18436f (MIT)
for c in $CLUSTERS; do
  kn "$c" get secret cilium-ca -o jsonpath="{.data['ca\.crt']}" | base64 --decode >> "$tmp/bundle.crt"
done
grep -c 'BEGIN CERTIFICATE' "$tmp/bundle.crt"
# [예상 - 미검증] 클러스터 수와 같다. 틀리면: cilium-ca Secret 의 ca.crt 가 여러 장인지 본다

{
  printf 'tls:\n  caBundle:\n    enabled: true\n    content: |\n'
  sed 's/^/      /' "$tmp/bundle.crt"
} > "$tmp/ca.yaml"

step "번들 배포와 재시작"
# 책 05-patch-sever-cert.sh 는 v1.18.5 이전 버그 회피용이라 1.20.5 에서는 쓰지 않는다
for c in $CLUSTERS; do
  cilium --context "kind-$c" upgrade --version "$CILIUM_VERSION" --reuse-values --values "$tmp/ca.yaml"
  restart_cilium "$c"
done

step "메시 상태"
for c in $CLUSTERS; do
  cilium --context "kind-$c" clustermesh status --wait
done
# [예상 - 미검증] 모든 노드와 KVStoreMesh 복제본이 나머지 클러스터에 연결된다. 근거: 책 p185.
# 틀리면: e3 의 troubleshoot 를 다시 실행하고 cilium-root-ca.crt ConfigMap 의 인증서 수를 본다

if [[ "${CONNECTIVITY:-0}" == 1 ]]; then
  step "쌍별 connectivity test (오래 걸린다)"
  list=($CLUSTERS)
  for ((i = 0; i < ${#list[@]}; i++)); do
    for ((j = i + 1; j < ${#list[@]}; j++)); do
      cilium connectivity test --context "kind-${list[$i]}" --multi-cluster "kind-${list[$j]}" \
        --test '!check-log-errors/no-errors-in-logs'
    done
  done
  # [예상 - 미검증] 모두 통과. 로그 오류 검사는 e3 의 의도된 오류 때문에 뺀다(책 p186)
fi
