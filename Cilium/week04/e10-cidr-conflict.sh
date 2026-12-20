#!/usr/bin/env bash
# LAB-04-E10 (지시서 LAB 09, 선택, 읽기 전용): 풀 CIDR가 이 VM의 주소, 경로, 추가로 준 CIDR(Service, VPN, 다른 클러스터)과 겹치는지 점검한다.
# 사용: bash week04/e10-cidr-conflict.sh [CIDR ...]    예: bash week04/e10-cidr-conflict.sh 10.43.0.0/16 192.168.0.0/24
# 충돌을 일부러 만드는 단계(경로 추가 등)는 스크립트로 두지 않는다. 격리 VM에서 사용자가 직접 하는 절차는 week04/README.md의 "LAB 09" 절에 있다.
# 상태: NOT RUN.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
require_lab_server
step() { printf '\n== %s\n' "$*"; }

# 인자 검사: cidr_range가 값을 산술 확장에 그대로 쓰므로 a.b.c.d/n 형식만 받는다.
for a in "$@"; do valid_cidr "$a" || die "인자가 IPv4 CIDR(a.b.c.d/n) 형식이 아니다: $a"; done

step "점검할 풀 CIDR(설정 맵)"
raw="$(lab_kube -n kube-system get configmap cilium-config -o jsonpath='{.data.cluster-pool-ipv4-cidr}')" || die "cilium-config를 읽지 못했다"
pools=()
for p in ${raw//,/ }; do
  if valid_cidr "$p"; then pools+=("$p"); else echo "IPv4 CIDR 형식이 아니라 건너뛴다: $p"; fi
done
if (( ${#pools[@]} == 0 )); then
  echo "cluster-pool-ipv4-cidr가 비어 있다(cluster-pool 모드가 아닐 수 있다). CiliumPodIPPool의 CIDR를 직접 인자로 준다"
fi
echo "풀: ${pools[*]:-(없음)}"
cands=("${pools[@]}" "$@")

step "비교 대상: 이 VM의 주소와 경로(Cilium 자신의 cilium_*, lxc* 인터페이스는 제외), 인자로 받은 CIDR"
# cilium_host는 노드 PodCIDR 안의 주소(/32)와 노드 PodCIDR 경로(dev cilium_host)를 갖는다. 풀과 겹치는 것이 정상이라 뺀다.
vm_nets="$({ ip -4 -o addr show | awk '$2 !~ /^(cilium_|lxc)/ {print $4}'; ip -4 route show | awk '$1 ~ /^[0-9]/ && $0 !~ / dev (cilium_|lxc)/ {print $1}'; } | sort -u)"
echo "--- VM 주소와 경로"
printf '%s\n' "$vm_nets"
echo "--- 인자로 받은 CIDR"
printf '%s\n' "$@"

step "겹침 검사"
hits=0; compared=0
for p in "${cands[@]}"; do
  while IFS= read -r net; do
    [[ -n "$net" ]] || continue
    [[ "$net" == */* ]] || net="$net/32"
    valid_cidr "$net" || continue
    compared=$((compared + 1))
    if cidr_overlaps "$p" "$net"; then
      echo "겹침: $p 와 VM의 $net"
      hits=$((hits + 1))
    fi
  done <<<"$vm_nets"
done
# 인자와 풀끼리도 비교한다(앞으로 배정될 풀, Service CIDR, VPN 대역 등)
for a in "$@"; do
  for p in "${pools[@]}"; do
    compared=$((compared + 1))
    if [[ "$a" != "$p" ]] && cidr_overlaps "$a" "$p"; then
      echo "겹침: 인자 $a 와 풀 $p"
      hits=$((hits + 1))
    fi
  done
done
echo "EXPECTED(설치 값 기준, 실행 결과 아님): 기본 풀 10.42.0.0/16은 Cilium 자신의 인터페이스를 뺀 이 VM의 주소와 경로에 겹치지 않는다. 풀이 /8처럼 넓으면 겹침이 나올 수 있다"
if (( ${#cands[@]} == 0 )); then
  echo "판정 보류: 비교할 풀도 인자도 없다. 풀 CIDR를 인자로 준다"
elif (( compared == 0 )); then
  echo "판정 보류: 비교한 쌍이 0개다(VM에 비교할 주소와 경로가 없다)"
elif (( hits == 0 )); then
  echo "판정: 겹침 0건(비교 $compared 쌍, Cilium 자신의 인터페이스와 경로는 제외, 비교한 대상 안에서만)"
else
  echo "판정: 겹침 $hits 건. 노드 주소나 경로와 겹치는 풀은 라우팅 장애의 원인 후보다(원인 확정 아님)"
fi
echo "주의: 앞으로 배정될 풀 목록 전체와 비교하려면 후보를 인자로 더한다. Cilium 자신의 경로는 제외했으므로 풀 안의 다른 노드 PodCIDR 경로는 여기서 보지 않는다"
