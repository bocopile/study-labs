#!/usr/bin/env bash
# LAB-04-E8 (지시서 LAB 06, 쓰기, 오퍼레이터를 잠시 멈춘다): 오퍼레이터가 없어도 이미 PodCIDR를 받은 노드의 새 파드가 IP를 받나?
# 선행: 격리 cluster-pool VM(cilium-lab-fault 권장). 기본 cilium-lab에서는 항상 거부한다. 멈추는 대상은 cilium-operator Deployment이고 끝나면 원래 복제본 수로 되돌린다.
# 한계: 노드가 하나라 "새 노드가 PodCIDR를 못 받는다"는 부분은 이 VM에서 볼 수 없다(문서와 소스 서술로만 둔다).
# 복구: 원래 복제본 수와 Deployment UID를 상태 파일에 저장한다. 죽었으면 --restore(또는 cleanup.sh)가 UID를 확인하고 되돌린다. 복구가 실패하면 종료 코드는 1이다.
# 상태: NOT RUN.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
NGINX_IMAGE="${NGINX_IMAGE:-nginx:1.27.5}"
step() { printf '\n== %s\n' "$*"; }
if [[ "${1:-}" == --restore ]]; then LAB04_CILIUM_CHECK=skip; fi   # 복구는 Cilium 상태와 무관하게 돌아야 한다
require_cluster_pool_vm deny
NS=w04-ipam
POD=op-down
DEP=cilium-operator

STATE="$(w04_state_file "$W04_OP_STATE")" || die "상태 디렉터리를 만들지 못했다"
W04_RLOG="$(dirname "$STATE")/w04-recover.log"
exec 3>&1   # 복구 트랩이 증적 파이프(tee)가 끊긴 뒤에도 출력을 시도할 원래 stdout

# 복구 모드: 이전 실행이 죽어서 복제본이 줄어든 채 남았을 때 쓴다. UID가 기록과 같을 때만 되돌린다.
if [[ "${1:-}" == --restore ]]; then
  w04_restore_operator || die "복구 실패. 위 메시지의 명령으로 직접 되돌린다"
  exit 0
fi
[[ $# -eq 0 ]] || die "사용: bash week04/e8-operator-down.sh [--restore]"
[[ ! -e "$STATE" ]] || die "이전 실행이 복구되지 않았다(기록 $STATE). 먼저 bash week04/e8-operator-down.sh --restore"

orig="$(lab_kube -n kube-system get deployment "$DEP" -o jsonpath='{.spec.replicas}')" || die "deployment $DEP 를 읽지 못했다"
[[ "$orig" =~ ^[1-9][0-9]*$ ]] || die "오퍼레이터 복제본이 $orig 이다. 이미 멈춘 상태에서는 시작하지 않는다(기록이 없으면 차트 값 기준으로 직접 되돌린다)"
dep_uid="$(lab_kube -n kube-system get deployment "$DEP" -o jsonpath='{.metadata.uid}')" || die "deployment UID를 읽지 못했다"
line="$(ipam_line)" || die "IPAM 줄을 읽지 못했다. 원인은 바로 위 메시지에 있다"
read -r n0 m cidr <<<"$line"
(( m - n0 >= 2 )) || die "남는 칸이 부족하다"

armed=no
on_exit() {
  rc=$?   # local은 쓰지 않는다: SIGPIPE로 죽는 중 트랩에서 local이 있으면 이후 명령이 실행되지 않는 것을 bash 5.3에서 관찰했다
  if [[ "$armed" == yes ]]; then
    w04_quiet_begin
    w04_restore_operator || rc=1
    w04_quiet_end
  fi
  exit "$rc"
}
trap on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

# 변경 직전에 원래 값과 UID를 파일에 남기고 복구를 켠다(scale이 서버에 반영된 뒤 끊겨도 복구된다).
w04_save_state "$STATE" "$(jq -cn --arg uid "$dep_uid" --argjson replicas "$orig" '{uid:$uid,replicas:$replicas}')" || die "상태 파일을 쓰지 못했다"
armed=yes
echo "기록: $STATE (UID $dep_uid, 복제본 $orig). 죽으면 bash week04/e8-operator-down.sh --restore"

step "기준선: 노드의 PodCIDR, 오퍼레이터 오류, 에이전트의 IPv4 줄"
before="$(lab_kube get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.ipam.podCIDRs}{"\n"}{end}')"
echo "CiliumNode: $before"
lab_kube get ciliumnodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.ipam.operator-status}{"\n"}{end}'
echo "OBSERVED: IPv4: $n0/$m allocated from $cidr"

step "변수 1개: $DEP 복제본 $orig -> 0"
lab_kube -n kube-system scale deployment "$DEP" --replicas=0
lab_kube -n kube-system wait --for=delete pod -l io.cilium/app=operator --timeout=120s || echo "(대기 대상이 없거나 시간 초과. 라벨은 차트 값 기준이라 확인이 필요하다)"

step "관찰 1: 이미 받은 PodCIDR는 그대로인가"
after="$(lab_kube get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.ipam.podCIDRs}{"\n"}{end}')"
echo "OBSERVED: $after"
[[ "$before" == "$after" ]] && echo "관측: 오퍼레이터를 멈추기 전후 CiliumNode의 podCIDRs가 같다" || echo "관측: 오퍼레이터를 멈추기 전후 CiliumNode의 podCIDRs가 다르다(전: $before)"

step "관찰 2: 오퍼레이터가 없는 동안 새 파드가 IP를 받나"
[[ -z "$(lab_kube -n "$NS" get pod "$POD" --ignore-not-found -o name 2>/dev/null)" ]] || die "파드 $POD 가 이미 있다. week04/cleanup.sh 뒤 다시 실행한다"
owned_namespace "$NS"
owned_run -n "$NS" "$POD" --image="$NGINX_IMAGE" --restart=Never
if lab_kube -n "$NS" wait --for=condition=Ready "pod/$POD" --timeout=180s; then
  echo "OBSERVED: podIP=$(lab_kube -n "$NS" get pod "$POD" -o jsonpath='{.status.podIP}'), IPv4 $(ipam_line || echo 읽지-못함)"
else
  echo "OBSERVED: 새 파드가 180초 안에 Ready가 되지 않았다. podIP='$(lab_kube -n "$NS" get pod "$POD" -o jsonpath='{.status.podIP}')'. 이벤트:"
  lab_kube -n "$NS" get events --sort-by=.lastTimestamp | tail -n 10
fi

step "정리: 파드를 지우고 오퍼레이터를 되돌린다"
w04_delete -n "$NS" pod "$POD" || echo "파드 $POD 삭제 실패. bash week04/cleanup.sh 로 다시 지운다" >&2
w04_restore_operator && armed=no || die "오퍼레이터 복구 실패(종료 코드 1). --restore 를 다시 실행한다"
echo "되돌린 뒤 CiliumNode의 operator-status와 IPv4 줄을 다시 읽는다. 정리: bash week04/cleanup.sh"
