#!/usr/bin/env bash
# LAB-09-E1 (읽기 전용): 클러스터 이름, ID, 풀 CIDR, 노드 PodCIDR, 메시 컴포넌트 유무. 선행: week09/up.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh

all_cidrs=""
for c in $CLUSTERS; do
  step "$c: context 와 설정 조회가 성공하는지"
  kn "$c" get configmap cilium-config -o name
  # 조회가 실패하면 아래 grep 의 빈 출력을 해석하지 않는다(set -e 로 여기서 멈춘다)

  step "$c: 이름, ID, 풀 CIDR, 노드 블록 크기"
  kn "$c" get configmap cilium-config -o yaml | grep -E 'cluster-id|cluster-name|cluster-pool-ipv4-cidr|cluster-pool-ipv4-mask-size'

  step "$c: 노드 PodCIDR"
  cidrs="$(k "$c" get ciliumnode -o jsonpath='{range .items[*]}{.spec.ipam.podCIDRs[0]}{"\n"}{end}')"
  echo "$cidrs"
  all_cidrs+="$cidrs"$'\n'

  step "$c: 메시 컴포넌트"
  kn "$c" get deploy,secret -o name | grep -i clustermesh || echo "(clustermesh 이름의 Deployment/Secret 없음)"
done

step "노드 PodCIDR 중복 (출력이 없어야 한다)"
printf '%s' "$all_cidrs" | grep . | sort | uniq -d
