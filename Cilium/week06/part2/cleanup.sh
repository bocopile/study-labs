#!/usr/bin/env bash
# LAB-06B 정리 (삭제): 풀 w6b-pool과 w6b 네임스페이스만 지운다. Cilium 설치와 앞글의 w6는 건드리지 않는다.
# 풀은 소유 표시와 UID를 확인하는 owned_delete로 지우고, 네임스페이스는 소유 라벨, 소유 표시, 06B-E1이 적어 둔 UID가 모두 맞을 때만 지운다.
source "$(dirname "$0")/../lib-week.sh"
LAB_OWNER=cilium-w06b
NS=w6b
require_lima
record "$0" "$@"
LAB06_EXPECT_KPR=any
require_env_a

step "풀 w6b-pool(클러스터 범위, 소유 표시가 있을 때만)"
if [[ -n "$(lab_kube get crd ciliumloadbalancerippools.cilium.io --ignore-not-found -o name)" ]]; then
  lab_kube get ciliumloadbalancerippools.cilium.io w6b-pool --ignore-not-found \
    -o custom-columns=NAME:.metadata.name,OWNER:".metadata.annotations.study-labs\.dev/owner"
  owned_delete ciliumloadbalancerippools.cilium.io w6b-pool
else
  echo "(CRD 없음)"
fi

step "w6b 삭제(소유 라벨, 소유 표시, UID가 모두 맞을 때만)"
RC=0
delete_lab_namespace "$NS" cilium-w06b || RC=1

step "남은 것"
lab_kube get namespace "$NS" --ignore-not-found
lab_kube get ciliumloadbalancerippools.cilium.io --ignore-not-found
exit "$RC"
