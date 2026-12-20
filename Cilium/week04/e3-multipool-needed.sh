#!/usr/bin/env bash
# LAB-04-E3 (쓰기, 워크로드와 풀): needed가 늘면 allocated에 /27이 붙나? 복제본 10, 30, 31, 40에서 allocated의 /27 개수를 센다.
# 선행: e3-install-multipool.sh를 끝낸 일회용 VM lima-cilium-lab-mpool. 기본 cilium-lab에서는 실행을 거부한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context mpool deny multi-pool
step() { printf '\n== %s\n' "$*"; }
M="$(cd "$(dirname "$0")" && pwd)/manifests"
NODE="$(hostname -s)"
POOL=acme-pool
STEPS="${STEPS:-10 30 31 40}"

node_json() { lab_kube get ciliumnode "$NODE" -o json; }
needed() { node_json | jq --arg p "$POOL" '[.spec.ipam.pools.requested[]? | select(.pool == $p) | .needed["ipv4-addrs"] // 0] | add // 0'; }
blocks() { node_json | jq --arg p "$POOL" '[.spec.ipam.pools.allocated[]? | select(.pool == $p) | .cidrs[]?] | length'; }
cidrs() { node_json | jq -c --arg p "$POOL" '[.spec.ipam.pools.allocated[]? | select(.pool == $p) | .cidrs[]?]'; }

[[ "$(blocks)" == 0 ]] ||
  die "$POOL의 블록이 이미 붙어 있다. 이전 실행의 결과가 섞이므로 week04/cleanup.sh 뒤 블록이 반납되길 기다리거나 VM을 새로 만든다"

step "준비: acme-pool, 어노테이션을 단 acme-corp 네임스페이스, 복제본 1개 워크로드"
owned_apply -f "$M/acme-pool.yaml" -f "$M/acme-namespace.yaml"
owned_apply -n acme-corp -f "$M/nginx-acme.yaml"
lab_kube -n acme-corp rollout status deployment/nginx --timeout=180s

step "대조군: 풀 default는 이 네임스페이스와 무관하다. 시작 상태의 spec.ipam.pools"
node_json | jq -c '.spec.ipam.pools'

# 바꾸는 변수는 복제본 수 하나다. 풀의 maskSize(27), 사전 할당 설정, 이미지는 그대로다.
for n in $STEPS; do
  [[ "$n" =~ ^[0-9]+$ ]] || die "STEPS는 정수 목록이다: $n"
  step "복제본 $n"
  owned_require -n acme-corp deployment nginx
  lab_kube -n acme-corp scale deployment nginx --replicas="$n"
  lab_kube -n acme-corp rollout status deployment/nginx --timeout=300s
  prev=-1
  for _ in $(seq 1 12); do          # 수요 기록과 블록 배정이 두 번 연속 같을 때까지(최대 60초)
    cur="$(needed)/$(blocks)"
    [[ "$cur" != "$prev" ]] || break
    prev="$cur"
    sleep 5
  done
  need="$(needed)"; got="$(blocks)"
  echo "spec.ipam.pools: $(node_json | jq -c '.spec.ipam.pools')"
  echo "OBSERVED: replicas=$n, $POOL needed=$need, allocated /27 개수=$got, CIDR=$(cidrs)"
  printf -v "seen_$n" %s "$got"
done

step "관측 요약: 복제본 수별 allocated 블록 수"
for n in $STEPS; do
  v="seen_$n"
  echo "replicas=$n allocated 블록 ${!v}개"
done
echo "operator-status: $(node_json | jq -c '.status.ipam["operator-status"] // {}')"
echo "다음: bash week04/e4-annotation-override.sh (이 VM에서 이어서). 정리: bash week04/cleanup.sh"
