#!/usr/bin/env bash
# LAB-04-E7 (지시서 LAB 04, 읽기 전용 골격): Worker를 추가하기 전과 뒤의 노드별 PodCIDR를 비교한다.
# 사용: bash week04/e7-worker-cidr.sh before     (Worker 추가 전, 스냅샷 저장)
#       bash week04/e7-worker-cidr.sh after      (Worker 추가 뒤, 비교)
# 이 스크립트는 Worker를 추가하지 않는다. 노드 추가는 격리 환경에서 사용자가 직접 한다. 절차의 뼈대와 미검증 항목은 week04/README.md의 "LAB 04" 절에 있다.
# 실행 위치: 서버 노드 VM(cilium-lab-fault 등 격리 VM). 쓰기는 증적 폴더의 스냅샷 파일 하나뿐이고 클러스터에는 쓰지 않는다.
# 상태: NOT RUN. Worker 추가 방법 자체는 이 저장소에서 검증한 적이 없다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
require_isolated_server   # 노드 수는 보지 않는다
step() { printf '\n== %s\n' "$*"; }
mode="${1:-}"
[[ "$mode" == before || "$mode" == after ]] || die "사용: bash week04/e7-worker-cidr.sh before|after"
snap="$(evidence_dir)/w04-e7-before.tsv"

snapshot() {
  lab_kube get ciliumnode -o json | jq -r '.items[] | [.metadata.name, (.spec.ipam.podCIDRs // [] | join(","))] | @tsv' | sort
}

step "현재 노드와 CiliumNode의 PodCIDR"
lab_kube get nodes -o wide
cur="$(snapshot)"
printf '%s\n' "$cur"
echo "풀 설정: $(lab_kube -n kube-system get configmap cilium-config -o jsonpath='cluster-pool-ipv4-cidr={.data.cluster-pool-ipv4-cidr} mask={.data.cluster-pool-ipv4-mask-size}')"

if [[ "$mode" == before ]]; then
  printf '%s\n' "$cur" >"$snap"
  echo "스냅샷 저장: $(basename "$snap") (증적 폴더)"
  echo "다음: Worker를 추가한 뒤 bash week04/e7-worker-cidr.sh after"
  exit 0
fi

[[ -r "$snap" ]] || die "before 스냅샷이 없다: $snap"
step "비교: 새 노드와 CIDR"
new=0; bad=0
declare -a all=()
while IFS=$'\t' read -r name cidrs; do
  [[ -n "$name" ]] || continue
  for c in $(tr ',' ' ' <<<"$cidrs"); do all+=("$name $c"); done
  if ! awk -F'\t' -v n="$name" '$1 == n {f = 1} END {exit !f}' "$snap"; then
    new=$((new + 1))
    echo "OBSERVED: 새 노드 $name 의 PodCIDR = ${cidrs:-(비어 있음)}"
    [[ -n "$cidrs" ]] || { echo "  PodCIDR가 비어 있다. 오퍼레이터 오류와 에이전트 로그를 본다(판정 보류)"; bad=$((bad + 1)); }
  fi
done <<<"$cur"
for ((i = 0; i < ${#all[@]}; i++)); do
  for ((j = i + 1; j < ${#all[@]}; j++)); do
    if cidr_overlaps "${all[i]#* }" "${all[j]#* }"; then
      echo "겹침: ${all[i]} 와 ${all[j]}"; bad=$((bad + 1))
    fi
  done
done
echo "EXPECTED(문서와 소스상, 실행 결과 아님): 새 노드마다 풀 안의 /24 하나가 배정되고 다른 노드와 겹치지 않는다"
if (( new == 0 )); then
  echo "판정 보류: 새 노드가 보이지 않는다. Worker 추가와 CiliumNode 생성을 먼저 확인한다"
elif (( bad == 0 )); then
  echo "판정: 새 노드 $new 개가 PodCIDR를 받았고 겹침 없음"
else
  echo "판정: 문제 $bad 건. 원인을 확정하지 않고 오퍼레이터의 operator-status와 로그를 읽는다"
fi
