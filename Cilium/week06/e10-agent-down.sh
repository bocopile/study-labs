#!/usr/bin/env bash
# LAB-06-E10 (쓰기, 선택, 환경 E): agent를 0개로 만들고 요청과 백엔드 삭제 뒤 요청을 나눠 기록한 뒤 되돌린다.
# 노드의 유일한 agent를 내린다. 이 구간에는 다른 Pod를 만들거나 지우지 않는다. 복구가 끝나지 않으면 VM을 다시 만든다.
# 선행: E2, KPR true. DaemonSet의 변경 전 nodeSelector를 상태 파일에 저장하고(lab_state_dir), 복구 뒤 저장한 값과 같은지 비교한다.
# 중간에 실패하거나 중단돼도 EXIT 처리에서 복구를 시도한다. 그래도 남으면 bash week06/e10-agent-down.sh --restore
# 일회용 VM(cilium-lab-w06)에서 실행하는 것을 권한다. 기본 cilium-lab에서는 LAB06_ALLOW_CLUSTER_CHANGE=yes 가 필요하다.
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"

PATCH_ON='{"spec":{"template":{"spec":{"nodeSelector":{"foo":"bar"}}}}}'
PATCH_OFF='{"spec":{"template":{"spec":{"nodeSelector":{"foo":null}}}}}'
selector_now() {
  lab_kube -n kube-system get ds cilium -o json | jq -cS '.spec.template.spec.nodeSelector // {}'
}

restore_agent() {
  local state before uid live_uid now
  state="$(lab_state_dir)/ds-cilium-nodeselector.json"
  if [[ ! -f "$state" ]]; then
    echo "복구 기록이 없다(바꾼 것이 없거나 이미 복구했다)"
    return 0
  fi
  step "복구: foo 키만 지운다(merge patch라 여러 번 실행해도 오류가 나지 않는다)"
  before="$(jq -cS .before "$state")"
  uid="$(jq -r .uid "$state")"
  live_uid="$(lab_kube -n kube-system get ds cilium -o jsonpath='{.metadata.uid}')"
  [[ "$uid" == "$live_uid" ]] || { echo "DaemonSet이 교체되어 복구를 보류한다(기록 UID $uid, 현재 $live_uid)" >&2; return 1; }
  lab_kube -n kube-system patch ds cilium --type=merge -p "$PATCH_OFF"
  lab_kube -n kube-system rollout status ds/cilium --timeout=150s
  cilium status --wait --wait-duration 2m
  lab_kube -n "$NS" rollout status deploy/httpd --timeout=180s || echo "(httpd 롤아웃이 아직 끝나지 않았다)"
  agent cilium-dbg service list | grep -F -A2 "$(cip)" || true
  for i in $(seq 1 20); do
    lab_kube -n "$NS" exec netshoot-client -- curl -s -m 2 -o /dev/null -w "%{http_code}\n" http://httpd 2>&1 | tail -1 || true
  done | sort | uniq -c
  now="$(selector_now)"
  if [[ "$now" == "$before" ]]; then
    echo restored
    rm -f "$state"
  else
    echo "복구 확인 실패: 저장한 nodeSelector=$before, 현재=$now. VM을 다시 만든다" >&2
    return 1
  fi
}

if [[ "${1:-}" == --restore ]]; then
  LAB06_EXPECT_KPR=any
  require_env_e
  restore_agent
  exit
fi

require_env_e
require_setup
PATCHED=0
on_exit() {
  local rc=$?
  trap - EXIT
  if (( PATCHED )); then
    echo "종료 처리: agent가 내려간 채라 복구를 시도한다" >&2
    restore_agent || rc=1
  fi
  exit "$rc"
}
trap on_exit EXIT
trap 'exit 130' INT TERM

step "변경 전 nodeSelector를 저장한다"
STATE="$(lab_state_dir)/ds-cilium-nodeselector.json"
[[ ! -f "$STATE" ]] || die "이전 복구 기록이 있다. bash week06/e10-agent-down.sh --restore 를 먼저 한다"
BEFORE="$(selector_now)"
echo "$BEFORE"
[[ "$(jq 'has("foo")' <<<"$BEFORE")" == false ]] || die "nodeSelector에 이미 foo가 있다. 이 시험의 표시와 겹치므로 바꾸지 않는다"
DS_UID="$(lab_kube -n kube-system get ds cilium -o jsonpath='{.metadata.uid}')"
jq -cn --arg uid "$DS_UID" --argjson before "$BEFORE" '{uid:$uid,before:$before}' >"$STATE.tmp" && mv "$STATE.tmp" "$STATE"

step "agent를 0개로 만든다(nodeSelector에 아무 노드에도 없는 라벨 foo=bar)"
PATCHED=1
lab_kube -n kube-system patch ds cilium --type=merge -p "$PATCH_ON"
sleep 10
lab_kube -n kube-system get pods -l k8s-app=cilium

step "agent 없이 요청 10번"
for i in $(seq 1 10); do
  rc=0
  out="$(lab_kube -n "$NS" exec netshoot-client -- curl -s -m 3 -o /dev/null -w "%{http_code}" http://httpd 2>&1)" || rc=$?
  echo "$i rc=$rc out=$out"
done

step "백엔드 하나를 지우고 요청 30번을 결과별로 센다"
POD="$(lab_kube -n "$NS" get pods -l app=httpd -o name | sed -n '1p')"
if lab_kube -n "$NS" delete "$POD" --wait=true --timeout=60s; then
  for i in $(seq 1 30); do
    lab_kube -n "$NS" exec netshoot-client -- curl -s -m 2 -o /dev/null -w "%{http_code}\n" http://httpd 2>&1 | tail -1 || true
  done | sort | uniq -c
else
  echo "(삭제가 60초 안에 끝나지 않았다. 요청 30번은 건너뛰고 복구로 간다)"
fi
lab_kube -n "$NS" get pods -l app=httpd -o wide
echo "EXPECTED(예측, 실행 결과 아님): 처음 10번은 200, 삭제 뒤에는 200과 000이 섞일 수 있고 새 Pod는 Pending이나 ContainerCreating일 수 있다. 맵 내용을 열어 보지 않았으므로 원인으로 확정하지 않는다"

restore_agent
PATCHED=0
trap - EXIT
