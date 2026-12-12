#!/usr/bin/env bash
# LAB-16-E8 (쓰기, 책 p327 과 v1.20.5 문서의 롤백. 블로그 LAB 에는 없다): 1.20.5 -> 1.19.11 로 helm rollback, 중단 시간 측정. 선행: e6
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
need_ns
[[ "$(agent_version)" == "$TO_VERSION" ]] || die "현재 $(agent_version). $TO_VERSION 에서 시작한다"

step "되돌릴 revision: 차트가 $FROM_VERSION 인 마지막 것"
helm history cilium -n kube-system
rev="$(helm history cilium -n kube-system -o json | jq -r --arg c "cilium-$FROM_VERSION" '[.[] | select(.chart == $c and (.status == "superseded" or .status == "deployed"))] | last | .revision // empty')"
[[ -n "$rev" ]] || die "$FROM_VERSION revision 이 없다"
echo "rollback 대상 revision=$rev"

baseline
t0="$(now)"; date -u +%H:%M:%S
helm rollback cilium "$rev" -n kube-system
rollout_all
date -u +%H:%M:%S
sleep 15
t1="$(now)"
cilium version
[[ "$(agent_version)" == "$FROM_VERSION" ]] || die "롤백 뒤 버전이 $(agent_version)"
kubectl get crd ciliumnetworkpolicies.cilium.io -o jsonpath='{.metadata.labels}{"\n"}'
step "집계"
summary "$t0" "$t1"
