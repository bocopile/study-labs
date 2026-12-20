#!/usr/bin/env bash
# LAB-04-E2 (쓰기, 워크로드만): /29니까 파드가 정확히 8개 뜰까? 복제본을 1개에서 REPLICAS개로 올려 IP를 받은 파드 수를 센다.
# 선행: e2-install-small-pool.sh를 끝낸 일회용 VM lima-cilium-lab-ipam29.
# 기본 cilium-lab(/24)에서는 LAB04_BASE_VM_CONTROL=yes일 때만 대조군으로 실행한다. 그때는 모두 IP를 받는 것이 정상이다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context ipam29 allow-control
step() { printf '\n== %s\n' "$*"; }
M="$(cd "$(dirname "$0")" && pwd)/manifests"
NS=w04-ipam
APP=nginx-ipam
REPLICAS="${REPLICAS:-10}"
[[ "$REPLICAS" =~ ^[0-9]+$ ]] && (( REPLICAS >= 2 && REPLICAS <= 20 )) || die "REPLICAS는 2~20의 정수로 준다"

pods_json() { lab_kube -n "$NS" get pods -l "app.kubernetes.io/name=$APP" -o json; }
with_ip() { pods_json | jq '[.items[] | select(.status.podIP != null and .metadata.deletionTimestamp == null)] | length'; }
stuck_names() { pods_json | jq -r '.items[] | select(.status.podIP == null and .metadata.deletionTimestamp == null) | .metadata.name' | sort; }
failed_names() {
  lab_kube -n "$NS" get events -o json | jq -r '.items[] |
    select(.reason == "FailedCreatePodSandBox" and (.message | test("unable to allocate IP"; "i"))) |
    .involvedObject.name' | sort -u
}
ipam_line() { local n m c; read -r n m c <<<"$(agent_ipam)" || die "IPAM 줄을 읽지 못했다"; echo "$n $m $c"; }
scale_to() { owned_require -n "$NS" deployment "$APP" && lab_kube -n "$NS" scale deployment "$APP" --replicas="$1"; }

step "기준선(변수를 바꾸기 전): 에이전트의 IPv4 줄"
read -r n0 m cidr <<<"$(ipam_line)"
[[ "$n0" =~ ^[0-9]+$ && "$m" =~ ^[0-9]+$ ]] || die "IPAM 줄의 n/m을 읽지 못했다"
free=$(( m - n0 ))
echo "OBSERVED: IPv4: $n0/$m allocated from $cidr  (n0=점유 중인 칸, m=할당기 분모)"
echo "EXPECTED(계산, 실행 결과 아님): nginx에 남는 칸 = m - n0 = $free. 총 주소 수가 아니라 이 값이 상한이다"
if [[ "$(hostname -s)" == "$LAB04_BASE_HOST" ]]; then
  (( free >= REPLICAS + 2 )) || die "대조군이 되려면 여유가 REPLICAS보다 커야 한다(여유 $free). 이 VM은 대조군으로 맞지 않는다"
else
  (( free < REPLICAS )) || echo "경고: 여유($free)가 REPLICAS($REPLICAS) 이상이라 이 풀에서는 고갈이 일어나지 않는다. 설치 값을 확인한다"
fi
echo "--- 기준선의 Allocated addresses"
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --all-addresses | sed -n '/Allocated addresses/,$p'

step "대조군: 복제본 1개(여유 안에 든다)"
owned_namespace "$NS"
owned_apply -n "$NS" -f "$M/nginx-ipam.yaml"
lab_kube -n "$NS" rollout status deployment/$APP --timeout=180s
echo "OBSERVED: IP를 받은 파드 $(with_ip)개, IPAM $(ipam_line)"

step "변수 1개를 바꾼다: 복제본 1 -> $REPLICAS (다른 값은 그대로)"
scale_to "$REPLICAS"
lab_kube -n "$NS" rollout status deployment/$APP --timeout=90s || echo "(시간 초과는 고갈 실험에서 예상되는 신호일 뿐 원인 판정이 아니다)"

step "관찰: 20초 간격 스냅샷 두 번(ContainerCreating은 이미지를 받는 동안에도 보인다)"
for snap in 1 2; do
  echo "--- 스냅샷 $snap"
  lab_kube -n "$NS" get pods -o wide
  echo "IP를 받은 파드: $(with_ip) / 요청 $REPLICAS, IPAM: $(ipam_line)"
  [[ "$snap" == 2 ]] || sleep 20
done
echo "--- 이벤트(최근 15줄)"
lab_kube -n "$NS" get events --sort-by=.lastTimestamp | tail -n 15
echo "--- 샌드박스 생성 실패 메시지(중복 제거)"
lab_kube -n "$NS" get events -o json | jq -r '.items[] | select(.reason == "FailedCreatePodSandBox") | .message' | sort -u | cut -c1-240 | head -n 5

step "판정 근거"
read -r n1 m1 _ <<<"$(ipam_line)"
[[ "$n1" =~ ^[0-9]+$ && "$m1" =~ ^[0-9]+$ ]] || die "IPAM 줄의 n/m을 읽지 못했다"
got="$(with_ip)"
want=$(( REPLICAS < free ? REPLICAS : free ))
stuck="$(stuck_names)"
stuck_n=$(grep -c . <<<"$stuck" || true)
matched=$(comm -12 <(printf '%s\n' "$stuck") <(failed_names) | grep -c . || true)
echo "EXPECTED(계산): IP를 받는 파드 수 = min(REPLICAS, m - n0) = $want"
echo "OBSERVED: IP를 받은 파드 $got, IP 없이 남은 파드 $stuck_n, 그중 할당 실패 이벤트가 있는 파드 $matched, IPAM $n1/$m1"
if (( stuck_n == 0 )); then
  echo "판정: 고갈 신호 없음. 모든 복제본이 IP를 받았다(대조군과 같은 결과)"
elif (( matched == stuck_n && n1 == m1 )); then
  echo "판정: 노드 층 가득 참과 일치. 멈춘 파드마다 할당 실패 이벤트가 있고 IPAM이 $n1/$m1 이다"
  (( got == want )) && echo "      IP를 받은 수도 계산($want)과 같다" ||
    echo "      다만 받은 수($got)가 계산($want)과 다르다. router, health, ingress, 시스템 파드의 점유를 Allocated addresses로 다시 센다"
else
  echo "판정: 원인 미확정. 멈춘 파드 $stuck_n 중 할당 실패 이벤트 $matched, IPAM $n1/$m1. ContainerCreating만으로 고갈이라 하지 않는다. 이벤트 전문과 에이전트 로그를 더 본다"
fi

step "반환 기록: 복제본을 0으로 줄이기 전후"
echo "전: IPAM $n1/$m1, 점유 목록"
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --all-addresses | sed -n '/Allocated addresses/,$p'
scale_to 0
lab_kube -n "$NS" wait --for=delete pod -l "app.kubernetes.io/name=$APP" --timeout=180s || true
for _ in $(seq 1 18); do
  read -r n2 _ _ <<<"$(ipam_line)"
  (( n2 == n0 )) && break
  sleep 5
done
echo "후: IPAM $n2/$m1, 점유 목록"
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --all-addresses | sed -n '/Allocated addresses/,$p'
echo "EXPECTED(계산): 후의 n은 기준선 n0=$n0 으로 돌아온다"
(( n2 == n0 )) && echo "판정: 반환 확인. $n1 -> $n2" || echo "판정: 아직 n=$n2 (n0=$n0). 90초 안에 돌아오지 않았다. 몇 분 뒤 다시 읽고 에이전트 로그를 본다"
echo "정리: bash week04/cleanup.sh (VM 삭제는 Mac에서 limactl delete -f)"
