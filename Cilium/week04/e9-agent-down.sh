#!/usr/bin/env bash
# LAB-04-E9 (지시서 LAB 07, 쓰기, 에이전트를 잠시 멈춘다): 에이전트가 없을 때 기존 파드, 새 파드, 삭제하는 파드는 어떻게 되나?
# 선행: 격리 cluster-pool VM(cilium-lab-fault 권장, 남는 칸 4개 이상). 기본 cilium-lab에서는 항상 거부한다.
# 방법: cilium DaemonSet의 nodeSelector에 w04-pause=true를 더해 파드를 내린다. 변경 전 nodeSelector와 DaemonSet UID를 상태 파일에 저장하고, 끝나면(EXIT 트랩) UID를 확인한 뒤 그 키를 뺀다. 죽었으면 --restore(또는 cleanup.sh)로 되돌린다. 복구가 실패하면 종료 코드는 1이다. DaemonSet 자체는 지우지 않는다.
# 상태: NOT RUN.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
step() { printf '\n== %s\n' "$*"; }
if [[ "${1:-}" == --restore ]]; then LAB04_CILIUM_CHECK=skip; fi   # 복구는 Cilium 상태와 무관하게 돌아야 한다
require_cluster_pool_vm deny
NS=w04-ipam
DS="$W04_DS"
KEY="$W04_KEY"
NGINX_IMAGE="${NGINX_IMAGE:-nginx:1.27.5}"

tcp_check() { # $1 보내는 파드 $2 받는 IP. nginx 이미지의 bash로 TCP 80 연결만 본다(5초 제한)
  [[ "$2" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || { echo "IP를 읽지 못했다($2)"; return 0; }
  lab_kube -n "$NS" exec "$1" -- timeout 5 bash -c 'exec 3<>/dev/tcp/$1/80 && echo connected' _ "$2" 2>&1 || echo "연결 실패 또는 시간 초과"
}

STATE="$(w04_state_file "$W04_AGENT_STATE")" || die "상태 디렉터리를 만들지 못했다"
W04_RLOG="$(dirname "$STATE")/w04-recover.log"
exec 3>&1   # 복구 트랩이 증적 파이프(tee)가 끊긴 뒤에도 출력을 시도할 원래 stdout

# 복구 모드: 이전 실행이 죽어서 nodeSelector에 $KEY 가 남았을 때 쓴다. UID가 기록과 같을 때만 되돌린다.
if [[ "${1:-}" == --restore ]]; then
  w04_restore_agent || die "복구 실패. 위 메시지의 명령으로 직접 되돌린다"
  exit 0
fi
[[ $# -eq 0 ]] || die "사용: bash week04/e9-agent-down.sh [--restore]"
[[ ! -e "$STATE" ]] || die "이전 실행이 복구되지 않았다(기록 $STATE). 먼저 bash week04/e9-agent-down.sh --restore"

ds_json="$(lab_kube -n kube-system get ds "$DS" -o json)" || die "DaemonSet $DS 를 읽지 못했다"
ds_uid="$(jq -er '.metadata.uid' <<<"$ds_json")" || die "DaemonSet UID를 읽지 못했다"
orig_sel="$(jq -cS '.spec.template.spec.nodeSelector // {}' <<<"$ds_json")" || die "nodeSelector를 읽지 못했다"
[[ "$orig_sel" != '{}' ]] ||
  die "DaemonSet에 nodeSelector가 없어 이 방법으로 멈추지 못한다. 방법을 바꾸기 전에 멈춘다"
jq -e --arg k "$KEY" 'has($k) | not' <<<"$orig_sel" >/dev/null ||
  die "nodeSelector에 $KEY 가 이미 있다. 이전 실행의 흔적일 수 있어 --restore 를 먼저 하거나 직접 확인한다"

armed=no
on_exit() {
  rc=$?   # local은 쓰지 않는다: SIGPIPE로 죽는 중 트랩에서 local이 있으면 이후 명령이 실행되지 않는 것을 bash 5.3에서 관찰했다
  if [[ "$armed" == yes ]]; then
    w04_quiet_begin
    w04_restore_agent || rc=1
    w04_quiet_end
  fi
  exit "$rc"
}
trap on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

step "기준선과 사전 파드: 에이전트가 있을 때 파드 둘(ad-a, ad-c)"
line="$(ipam_line)" || die "IPAM 줄을 읽지 못했다. 원인은 바로 위 메시지에 있다"
read -r n0 m cidr <<<"$line"
(( m - n0 >= 4 )) || die "남는 칸이 $(( m - n0 ))개다. 4개 이상이 필요하다"
for p in ad-a ad-c; do
  [[ -z "$(lab_kube -n "$NS" get pod "$p" --ignore-not-found -o name 2>/dev/null)" ]] || die "파드 $p 가 이미 있다. week04/cleanup.sh 뒤 다시 실행한다"
done
owned_namespace "$NS"
owned_run -n "$NS" ad-a --image="$NGINX_IMAGE" --restart=Never
owned_run -n "$NS" ad-c --image="$NGINX_IMAGE" --restart=Never
lab_kube -n "$NS" wait --for=condition=Ready pod/ad-a pod/ad-c --timeout=180s
ipc="$(lab_kube -n "$NS" get pod ad-c -o jsonpath='{.status.podIP}')"
echo "OBSERVED: ad-c IP=$ipc, 에이전트 있음에서 ad-a -> ad-c: $(tcp_check ad-a "$ipc")"
echo "OBSERVED: IPv4: $(ipam_line || echo 읽지-못함)"

step "변수 1개: 에이전트 DaemonSet 파드를 내린다"
# 변경 직전에 원래 nodeSelector와 UID를 파일에 남기고 복구를 켠다. patch가 서버에 반영된 뒤 끊겨도 복구된다(armed를 patch보다 먼저 켠다).
w04_save_state "$STATE" "$(jq -cn --arg uid "$ds_uid" --argjson sel "$orig_sel" '{uid:$uid,nodeSelector:$sel}')" || die "상태 파일을 쓰지 못했다"
armed=yes
echo "기록: $STATE (UID $ds_uid, 원래 nodeSelector $orig_sel). 죽으면 bash week04/e9-agent-down.sh --restore"
lab_kube -n kube-system patch ds "$DS" --type=json -p "[{\"op\":\"add\",\"path\":\"/spec/template/spec/nodeSelector/$KEY\",\"value\":\"true\"}]"
lab_kube -n kube-system wait --for=delete pod -l k8s-app=cilium --timeout=120s || echo "(라벨은 차트 값 기준이라 확인이 필요하다)"

step "관찰 1: 에이전트가 없을 때 기존 파드끼리 TCP 80 연결"
echo "OBSERVED: ad-a -> ad-c: $(tcp_check ad-a "$ipc")"
echo "참고: 한 번의 TCP 연결 결과이며 데이터 플레인 전체의 결과가 아니다"

step "관찰 2: 새 파드(ad-b)는 IP를 받나"
owned_run -n "$NS" ad-b --image="$NGINX_IMAGE" --restart=Never
lab_kube -n "$NS" wait --for=condition=Ready pod/ad-b --timeout=60s || echo "(60초 안에 Ready가 되지 않았다. 아래 파드 상태와 이벤트를 읽는다)"
lab_kube -n "$NS" get pod ad-b -o wide
lab_kube -n "$NS" get events --sort-by=.lastTimestamp | tail -n 8

step "관찰 3: 에이전트가 없을 때 기존 파드(ad-c)를 지운다"
owned_delete --no-wait -n "$NS" pod ad-c
sleep 20
lab_kube -n "$NS" get pod ad-c -o wide --ignore-not-found
echo "--- 삭제 대기열 디렉터리(경로는 소스의 defaults.DeleteQueueDir 기준, 확인 필요)"
sudo ls -la /run/cilium/deleteQueue 2>&1 || true

step "복구: 에이전트를 되돌리고 ad-b가 IP를 받는지, n이 어떻게 되는지 본다"
w04_restore_agent && armed=no || die "에이전트 복구 실패(종료 코드 1). --restore 를 다시 실행한다"
lab_kube -n "$NS" wait --for=condition=Ready pod/ad-b --timeout=300s || echo "ad-b가 아직 Ready가 아니다. 이벤트를 읽는다"
echo "OBSERVED: ad-b IP=$(lab_kube -n "$NS" get pod ad-b -o jsonpath='{.status.podIP}'), IPv4: $(ipam_line || echo 읽지-못함)"
lab_kube -n "$NS" get pod ad-a ad-b ad-c -o wide --ignore-not-found
echo "정리: bash week04/cleanup.sh"
