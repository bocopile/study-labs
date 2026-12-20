#!/usr/bin/env bash
# LAB-06-E8 (삭제): 앞글 실습이 만든 w6 네임스페이스만 지운다. Cilium 설치는 건드리지 않는다.
# 소유 라벨(study-lab=cilium-w06), 소유 표시, E2가 적어 둔 UID가 모두 맞을 때만 지운다. 맞지 않으면 건너뛰고 남은 것을 보인다.
# E9, E10의 복구 기록이 남아 있으면 먼저 복구하라고 알리고 멈춘다. 뒷글(06B)은 week06/part2/cleanup.sh가 맡는다.
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"
LAB06_EXPECT_KPR=any   # E9가 실패해 KPR이 꺼져 있어도 정리는 할 수 있어야 한다
require_env_a

step "E9, E10 복구 기록 확인"
DIR="$(lab_state_dir)"
PENDING=0
for f in helm-kpr.json ds-cilium-nodeselector.json; do
  if [[ -f "$DIR/$f" ]]; then
    echo "복구 기록이 남아 있다: $DIR/$f"
    PENDING=1
  fi
done
if (( PENDING )); then
  die "먼저 복구한다: bash week06/e9-kpr-off.sh --restore, bash week06/e10-agent-down.sh --restore (해당하는 것만)"
fi

step "남은 캡처 프로세스(보기만 하고 종료하지 않는다)"
pgrep -af 'tcpdump -nni any' || echo "(없음)"

step "w6 삭제(소유 라벨, 소유 표시, UID가 모두 맞을 때만)"
RC=0
delete_lab_namespace "$NS" cilium-w06 || RC=1

step "남은 것"
lab_kube get namespace "$NS" --ignore-not-found
echo "Cilium 설치와 일회용 VM은 그대로다. 일회용 VM 삭제는 Mac에서: limactl delete -f cilium-lab-w06"
exit "$RC"
