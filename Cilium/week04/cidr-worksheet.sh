#!/usr/bin/env bash
# LAB-04-W (정적 계산, 클러스터 접근 없음): CIDR 계산 워크시트. Mac이나 VM 어디서든 실행한다.
# 사용: bash week04/cidr-worksheet.sh 10.0.84.8/29 [--used 4]
#       bash week04/cidr-worksheet.sh 10.0.42.0/28 10.0.84.0/28 10.42.0.0/16
# 한 줄에 CIDR 하나를 계산한다. --used N을 주면 Cilium 규칙(총 주소 수 - 2) 기준 남는 칸도 센다.
# 이 값은 소스와 문서의 규칙으로 계산한 것이며 실행 중인 클러스터의 값이 아니다.
# 규칙 출처: v1.20.5 문서(cluster-pool) "블록마다 네트워크와 브로드캐스트 주소 2개 예약",
#            Multi-Pool은 allowFirstIP/allowLastIP로 풀이 바꿀 수 있어 이 스크립트는 기본값만 계산한다.
set -euo pipefail
source "$(dirname "$0")/guard.sh" 2>/dev/null || true
die() { echo "중단: $*" >&2; exit 1; }

# guard.sh가 lab_kube 등을 요구하지 않는 계산 함수만 쓰므로, source에 실패하면 아래에서 직접 정의한다.
if ! declare -F cidr_range >/dev/null; then
  ip2int() { local IFS=. a b c d; read -r a b c d <<<"$1"; echo $(( (a << 24) + (b << 16) + (c << 8) + d )); }
  cidr_range() {
    local ip="${1%/*}" n="${1#*/}" start size
    start="$(ip2int "$ip")"; size=$(( 1 << (32 - n) ))
    start=$(( start & ~(size - 1) & 0xFFFFFFFF )); echo "$start $(( start + size - 1 ))"
  }
fi

int2ip() { echo "$(( ($1 >> 24) & 255 )).$(( ($1 >> 16) & 255 )).$(( ($1 >> 8) & 255 )).$(( $1 & 255 ))"; }

used=""
cidrs=()
while (( $# )); do
  case "$1" in
    --used) [[ "${2:-}" =~ ^[0-9]+$ ]] || die "--used 뒤에는 정수를 준다"; used="$2"; shift 2 ;;
    *) cidrs+=("$1"); shift ;;
  esac
done
(( ${#cidrs[@]} )) || die "CIDR를 하나 이상 준다. 예: bash week04/cidr-worksheet.sh 10.0.84.8/29 --used 4"

printf '%-20s %-6s %-14s %-14s %-8s %-10s %s\n' CIDR 접두사 첫주소 끝주소 총주소 Cilium기본 비고
for c in "${cidrs[@]}"; do
  [[ "$c" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/([0-9]|[12][0-9]|3[0-2])$ ]] || die "형식이 a.b.c.d/n 이 아니다: $c"
  n="${c#*/}"
  read -r first last <<<"$(cidr_range "$c")"
  total=$(( last - first + 1 ))
  usable=$(( total > 2 ? total - 2 : 0 ))
  note=""
  [[ "$(int2ip "$first")/$n" == "$c" ]] || note="호스트 비트가 있어 네트워크 주소로 내렸다. "
  (( n >= 31 )) && note+="/31 이상은 기본 규칙(2개 예약)을 그대로 적용하지 않는 경우가 있다(Multi-Pool 문서). "
  (( n == 30 )) && note+="cluster-pool의 최소 마스크(문서). "
  [[ -z "$used" ]] || note+="남는 칸 $(( usable > used ? usable - used : 0 )) (사용 $used). "
  printf '%-20s /%-5s %-14s %-14s %-8s %-10s %s\n' "$c" "$n" "$(int2ip "$first")" "$(int2ip "$last")" "$total" "$usable" "$note"
done
echo "총주소는 2^(32-접두사)이고 Cilium기본은 거기서 2를 뺀 값이다. 실제로 파드에 남는 수는 router, health, ingress와 시스템 파드의 점유를 더 뺀 값이다."
