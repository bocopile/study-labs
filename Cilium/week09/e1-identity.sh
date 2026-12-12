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
  # [예상 - 미검증] cluster-name 은 클러스터 이름, cluster-id 는 red=1 green=2 blue=3, 풀은 10.<id>.0.0/16, mask 24.
  # 근거: values-<이름>.yaml, 책 표 9-1. 틀리면: helm --context kind-<이름> -n kube-system get values cilium

  step "$c: 노드 PodCIDR"
  cidrs="$(k "$c" get ciliumnode -o jsonpath='{range .items[*]}{.spec.ipam.podCIDRs[0]}{"\n"}{end}')"
  echo "$cidrs"
  all_cidrs+="$cidrs"$'\n'
  # [예상 - 미검증] 노드 3개에 10.<id>.x.0/24 가 하나씩(블로그의 단일 노드 1개와 다르다).
  # 근거: 풀 /16, mask 24. 틀리면: kubectl --context kind-<이름> get ciliumnode -o yaml

  step "$c: 메시 컴포넌트"
  kn "$c" get deploy,secret -o name | grep -i clustermesh || echo "(clustermesh 이름의 Deployment/Secret 없음)"
  # [예상 - 미검증] e3 전에는 없다. 근거: values 에 clustermesh 가 없다. 틀리면: 이미 메시를 켠 클러스터다
done

step "노드 PodCIDR 중복 (출력이 없어야 한다)"
printf '%s' "$all_cidrs" | grep . | sort | uniq -d
# [예상 - 미검증] 중복 없음. 근거: 클러스터마다 풀이 다르다. 틀리면: 메시 요건 위반이므로 e3 로 가지 않는다
