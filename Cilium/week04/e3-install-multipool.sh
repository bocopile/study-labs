#!/usr/bin/env bash
# LAB-04-E3 설치 (쓰기, Cilium 설치 값 변경): IPAM 모드를 multi-pool로 하고 default 풀(10.10.0.0/16, maskSize 27)을 만든다.
# 선행: 일회용 VM lima-cilium-lab-mpool(--param installCilium=false로 만든 것). 기본 cilium-lab에서는 실행을 거부한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context mpool deny
step() { printf '\n== %s\n' "$*"; }
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

step "설치 전 확인: Cilium이 없어야 한다"
[[ "$(lab_helm list --all --filter '^cilium$' -o json | jq length)" == 0 ]] ||
  die "cilium Helm 릴리스가 이미 있다. IPAM 모드는 설치 때 정하므로 VM을 지우고 installCilium=false로 다시 만든다"

step "풀 후보 10.10.0.0/16, 10.20.0.0/16, 10.30.0.0/16이 이 VM의 주소와 경로에 겹치지 않는지 확인"
ip -4 addr show
ip route
assert_cidrs_free 10.10.0.0/16 10.20.0.0/16 10.30.0.0/16
echo "겹침 없음"

step "설치: ipam.mode=multi-pool, bpf.masquerade=true, default 풀 (라우팅은 기본 값 파일의 VXLAN 터널 그대로)"
lab_helm install cilium cilium --repo https://helm.cilium.io --version "$CILIUM_VERSION" \
  -f "$ROOT/vm/cilium-lab-values.yaml" \
  --set ipam.mode=multi-pool --set bpf.masquerade=true \
  --set 'ipam.operator.autoCreateCiliumPodIPPools.default.ipv4.cidrs={10.10.0.0/16}' \
  --set ipam.operator.autoCreateCiliumPodIPPools.default.ipv4.maskSize=27
cilium status --wait
bash "$ROOT/common/install-monitoring.sh" || echo "경고: Grafana 설치 실패(실습에는 영향 없음). bash common/install-monitoring.sh 로 다시 시도한다"

step "확인: 모드, KubeProxyReplacement, default 풀"
mode="$(lab_kube -n kube-system get configmap cilium-config -o jsonpath='{.data.ipam}')"
echo "OBSERVED: cilium-config의 ipam = $mode"
[[ "$mode" == multi-pool ]] || die "ipam 모드가 multi-pool이 아니다"
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep KubeProxyReplacement
for _ in $(seq 1 24); do
  [[ -n "$(lab_kube get ciliumpodippool default --ignore-not-found -o name)" ]] && break
  sleep 5
done
lab_kube get ciliumpodippool
lab_kube get ciliumpodippool default -o jsonpath='{.spec.ipv4}{"\n"}'
echo "다음: bash week04/e3-multipool-needed.sh"
