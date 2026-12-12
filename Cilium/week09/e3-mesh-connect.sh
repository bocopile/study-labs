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

step "kvstoremesh 에서 원격 연결 점검"
kn "$last" exec deployment/clustermesh-apiserver -c kvstoremesh -- \
  clustermesh-apiserver kvstoremesh-dbg troubleshoot "$first" || echo "(exit=$?)"
# 다음: e4-ca-bundle.sh
