#!/usr/bin/env bash
# LAB-09-E3 (쓰기, 블로그에 없는 새 ID): CA 를 맞추지 않고 메시를 켜면 어디서 실패하나? 선행: week09/up.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

step "각 control-plane 노드 IP 로 메시 값 만들기 (저장소 밖 임시 파일)"
# 출처: github.com/isovalent/cilium-up-and-running chapter09/02-generate-cilium-config.sh, cilium.template.yaml @ a18436f (MIT)
{
  cat <<'YAML'
clustermesh:
  useAPIServer: true
  apiserver:
    service:
      type: NodePort
      nodePort: 32379
    tls:
      authMode: cluster
  config:
    enabled: true
    clusters:
YAML
  for c in $CLUSTERS; do
    ip="$(k "$c" get node "$c-control-plane" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')"
    printf '      - name: %s\n        port: 32379\n        ips: ["%s"]\n' "$c" "$ip"
  done
} > "$tmp/mesh.yaml"
cat "$tmp/mesh.yaml"

step "클러스터마다 메시 켜기"
for c in $CLUSTERS; do
  cilium --context "kind-$c" upgrade --version "$CILIUM_VERSION" --reuse-values --values "$tmp/mesh.yaml"
  restart_cilium "$c" || echo "$c: status --wait 가 실패했다. 메시 미연결이 원인인지 아래에서 본다"
done

step "연결 상태"
first="${CLUSTERS%% *}"
last="${CLUSTERS##* }"
cilium --context "kind-$last" clustermesh status || echo "(exit=$?)"
# [예상 - 미검증] 노드가 원격 클러스터에 연결되지 않았다고 나온다. 근거: 책 p184, 클러스터마다 CA 가 다르다.
# 틀리면: 연결됐다면 클러스터가 CA 를 공유하는 것이다. cilium-ca Secret 의 지문을 비교한다

step "kvstoremesh 에서 원격 연결 점검"
kn "$last" exec deployment/clustermesh-apiserver -c kvstoremesh -- \
  clustermesh-apiserver kvstoremesh-dbg troubleshoot "$first" || echo "(exit=$?)"
# [예상 - 미검증] TCP 는 성립하고 TLS 가 "x509: certificate signed by unknown authority" 로 실패한다.
# 근거: 책 p184, 블로그 "메시가 안 붙으면" 절. 틀리면: TCP 부터 실패하면 NodePort 32379 와 노드 IP 를 본다
# 다음: e4-ca-bundle.sh
