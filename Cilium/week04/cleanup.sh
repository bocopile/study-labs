#!/usr/bin/env bash
# LAB-04-E5 (삭제): week04 실습이 만든 워크로드, 네임스페이스, 풀만 지운다. Cilium은 지우지 않는다.
# 소유자 표시(cilium-w04)가 없는 객체는 건너뛴다. 일회용 VM 삭제는 Mac에서 직접 한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context any
step() { printf '\n== %s\n' "$*"; }

step "acme-corp: 파드, 워크로드, 네임스페이스"
owned_delete -n acme-corp pod control override
owned_delete -n acme-corp deployment nginx
owned_delete namespace acme-corp

step "w04-ipam: 워크로드, 네임스페이스"
owned_delete -n w04-ipam deployment nginx-ipam
owned_delete namespace w04-ipam

step "풀(CRD가 있을 때만)"
if [[ -n "$(lab_kube get crd ciliumpodippools.cilium.io --ignore-not-found -o name)" ]]; then
  owned_delete ciliumpodippool acme-pool foobar-pool
fi

step "남은 것"
lab_kube get namespace acme-corp w04-ipam --ignore-not-found
echo "default 풀과 Cilium 설치는 그대로다. 일회용 VM은 Mac에서: limactl delete -f $(hostname -s | sed 's/^lima-//')"
