#!/usr/bin/env bash
# LAB-04-E2 설치 (쓰기, Cilium 설치 값 변경): 풀을 /28 둘, 노드 몫을 /29로 줄여 설치한다.
# 선행: 일회용 VM lima-cilium-lab-ipam29(--param installCilium=false로 만든 것). 기본 cilium-lab에서는 실행을 거부한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context ipam29 deny
step() { printf '\n== %s\n' "$*"; }
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
POOLS=(10.0.42.0/28 10.0.84.0/28)

step "설치 전 확인: Cilium이 없어야 한다"
[[ "$(lab_helm list --all --filter '^cilium$' -o json | jq length)" == 0 ]] ||
  die "cilium Helm 릴리스가 이미 있다. 풀 크기와 마스크는 설치 뒤에 바꿀 수 없으므로 VM을 지우고 installCilium=false로 다시 만든다"

step "풀 후보가 이 VM의 주소와 경로에 겹치지 않는지 확인"
ip -4 addr show
ip route
assert_cidrs_free "${POOLS[@]}"
echo "겹침 없음: ${POOLS[*]}"

step "변수: clusterPoolIPv4MaskSize 24 -> 29, 풀 목록 두 /28 (나머지는 vm/cilium-lab-values.yaml 그대로)"
lab_helm install cilium cilium --repo https://helm.cilium.io --version "$CILIUM_VERSION" \
  -f "$ROOT/vm/cilium-lab-values.yaml" \
  --set ipam.operator.clusterPoolIPv4MaskSize=29 \
  --set 'ipam.operator.clusterPoolIPv4PodCIDRList={10.0.42.0/28,10.0.84.0/28}'
cilium status --wait
lab_kube -n kube-system rollout status deployment/coredns --timeout=180s

step "관찰: 파드 목록과 에이전트의 IPAM 줄"
lab_kube get pods -A -o wide
read -r n m cidr <<<"$(agent_ipam)" || die "IPAM 줄을 읽지 못했다"
echo "OBSERVED(이 실행의 출력): IPv4: $n/$m allocated from $cidr"
echo "EXPECTED(계산, 실행 결과 아님): 분모 m은 8 - 2 = 6, 노드의 CIDR은 두 /28 안의 /29 하나"
[[ "$m" == 6 ]] && echo "판정: 분모 6이 계산과 일치" || echo "판정: 분모가 6이 아니다. 8에서 2를 뺀 설명을 그대로 믿지 않고 소스와 출력을 다시 읽는다"
echo "다음: bash week04/e2-pool-exhaustion.sh"
