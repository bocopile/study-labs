#!/usr/bin/env bash
# LAB-04-E11 (지시서 LAB 10, 읽기 전용): IPAM 사용률과 오류 신호를 한 번에 읽는다. 노드 층은 n/m과 에이전트 지표, 풀 층은 operator-status다.
# 임계값(80, 90)은 이 스크립트의 예시이고 Cilium 문서에 근거가 없다. 지표 이름은 v1.20.5 문서 기준이고 출력은 환경에서 확인한다.
# 전제: 노드 1대짜리 VM. cilium DaemonSet의 한 파드(ds/cilium이 고르는 파드)만 읽으므로 노드가 여럿이면 노드마다 파드를 지정해야 한다.
# 상태: NOT RUN.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
require_lab_server   # 노드 수는 보지 않는다. 다만 에이전트 줄은 이 VM의 cilium DaemonSet 중 한 파드만 읽는다(노드가 여럿이면 어느 노드인지 알 수 없다)
step() { printf '\n== %s\n' "$*"; }
WARN_PCT="${WARN_PCT:-80}"; CRIT_PCT="${CRIT_PCT:-90}"

step "노드 층: 에이전트의 IPv4 줄 n/m과 사용률"
line="$(ipam_line)" || die "IPAM 줄을 읽지 못했다(cluster-pool, kubernetes 모드의 줄만 읽는다. multi-pool 등에서는 이 줄이 없을 수 있다)"
read -r n m cidr <<<"$line"
pct=$(( n * 100 / m ))
echo "OBSERVED: IPv4: $n/$m allocated from $cidr (사용률 $pct%)"
if (( pct >= CRIT_PCT )); then echo "판정: 사용률 $pct% >= $CRIT_PCT% (예시 임계값, 위험 쪽)"
elif (( pct >= WARN_PCT )); then echo "판정: 사용률 $pct% >= $WARN_PCT% (예시 임계값, 주의 쪽)"
else echo "판정: 사용률 $pct% 임계값 아래(예시 임계값 기준)"; fi

step "에이전트 지표 중 IPAM 관련(지표를 켠 경우, 이름은 문서 기준)"
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg metrics list 2>&1 | grep -E 'ipam_capacity|ip_addresses|ipam_events' ||
  echo "(출력 없음: 지표 이름이나 명령 지원 여부를 이 버전에서 확인한다)"

step "풀 층: 오퍼레이터가 CiliumNode에 남긴 오류"
errs="$(lab_kube get ciliumnodes -o json | jq -r '.items[] | select((.status.ipam["operator-status"].error // "") != "") | [.metadata.name, .status.ipam["operator-status"].error] | @tsv')"
if [[ -n "$errs" ]]; then echo "OBSERVED: 오류가 있는 노드"; printf '%s\n' "$errs"; else echo "OBSERVED: operator-status.error가 있는 노드 없음(조회 시점. 소진을 배제하지는 못한다)"; fi

step "Prometheus를 쓰는 경우의 질의 예시(이 스크립트는 실행하지 않는다, 미검증)"
# 라벨 근거: v1.20.5 문서(metrics.rst)와 소스(pkg/ipam/allocator.go)에서 cilium_ipam_capacity는 (family, cidr), cilium_ip_addresses는 (family) 라벨이다.
# 두 지표의 라벨 집합이 달라 그대로 나누면 맞지 않으므로 cidr 라벨을 sum으로 걷어낸 뒤 나눈다. instance는 수집 설정에서 붙는 라벨이라 예시다.
cat <<'PROMQL'
sum by (instance) (cilium_ip_addresses{family="ipv4"}) / sum by (instance) (cilium_ipam_capacity{family="ipv4"})
PROMQL
echo "family, cidr 라벨은 문서와 소스 기준이고 실제 노출은 미검증이다. instance 등 나머지 라벨과 지표 접두사는 수집 설정에 따라 다르다. 오퍼레이터의 IPAM 지표는 문서상 AWS, Alibaba Cloud, Azure 플러그인에서만 켜진다"
