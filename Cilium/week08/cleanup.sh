#!/usr/bin/env bash
# 8주차 정리 (삭제, 원복): 중간에 끊긴 실습이 남긴 것을 지우고 바꾼 Helm 값과 노드 라벨을 되돌린다. 클러스터는 common/kind/down.sh
# 지우는 기준: 리소스는 소유 표시(study-labs.dev/owner)와 UID 조건이 맞을 때만(owned_delete), 컨테이너는 소유 라벨과 만들 때 적어 둔 ID가 맞을 때만.
# 맞지 않으면 건너뛰고 종료 코드 1로 알린다. 이 정적 작성본은 실행한 적이 없다(NOT RUN).
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b cleanup

RC=0
step "컨테이너"
rm_container w8-frr || RC=1
rm_container w8-client || RC=1

step "리소스(소유 표시가 맞는 것만)"
for f in lrp-app traffic-distribution dsr-app; do owned_delete -n default -f "$M/$f.yaml" || RC=1; done
if kubectl get crd ciliumlocalredirectpolicies.cilium.io >/dev/null 2>&1; then
  owned_delete -f "$M/lrp-policy.yaml" || RC=1
fi
if kubectl get crd ciliumbgpclusterconfigs.cilium.io >/dev/null 2>&1; then
  owned_delete ciliumbgpclusterconfig frr || RC=1
  owned_delete -n default -f "$M/maglev.yaml" || RC=1
fi

step "노드 라벨과 Helm 값(복구 기록이 있을 때만)"
restore_maglev_labels || RC=1
for key in maglev-bgp dsr maglev xdp lrp; do restore_values "$key" || RC=1; done

step "남은 것"
kubectl -n default get pod,svc
docker ps -a --filter 'label=lab=cilium-w08' --format '{{.Names}}\t{{.Status}}'
helm -n kube-system get values cilium
exit "$RC"
