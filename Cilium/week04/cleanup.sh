#!/usr/bin/env bash
# LAB-04-E5 (삭제): week04 실습이 만든 워크로드, 네임스페이스, 풀만 지운다. Cilium은 지우지 않는다.
# 소유자 표시(cilium-w04)가 없는 객체는 건너뛴다. 일회용 VM 삭제는 Mac에서 직접 한다.
# 맨 앞에서 E8(오퍼레이터 복제본), E9(DaemonSet nodeSelector)의 복구 기록이 남아 있으면 UID를 확인하고 되돌린다.
# 항목 하나가 실패해도 나머지를 계속 지우고, 하나라도 실패하면 종료 코드는 1이다.
# 주의: README나 본문의 '스크립트 없이' 명령으로 만든 객체에는 소유 표시가 없어 여기서 지우지 않는다. kubectl delete로 따로 지운다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_lab_server
step() { printf '\n== %s\n' "$*"; }
rc=0
del() { w04_delete "$@" || { echo "삭제 실패: $*" >&2; rc=1; }; }

step "E8, E9 복구 기록 확인(있으면 되돌린다)"
w04_restore_operator || rc=1
w04_restore_agent || rc=1

step "acme-corp: 파드, 워크로드, 네임스페이스"
del -n acme-corp pod control override
del -n acme-corp deployment nginx
del namespace acme-corp

step "w04-ipam: 워크로드, 네임스페이스"
del -n w04-ipam pod ip-release op-down ad-a ad-b ad-c
del -n w04-ipam deployment nginx-ipam
del namespace w04-ipam

step "풀(CRD가 있을 때만)"
if [[ -n "$(lab_kube get crd ciliumpodippools.cilium.io --ignore-not-found -o name)" ]]; then
  del ciliumpodippool acme-pool foobar-pool
fi

step "남은 것"
lab_kube get namespace acme-corp w04-ipam --ignore-not-found
echo "default 풀과 Cilium 설치는 그대로다. 일회용 VM은 Mac에서: limactl delete -f $(hostname -s | sed 's/^lima-//')"
(( rc == 0 )) || { echo "일부 정리가 실패했다(종료 코드 1). 위 메시지를 확인한다" >&2; exit 1; }
