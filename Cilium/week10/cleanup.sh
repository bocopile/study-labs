#!/usr/bin/env bash
# LAB-10 정리 (삭제, 원복): L2, BGP 자원과 컨테이너를 지우고 Helm 값을 되돌린다. 클러스터는 common/kind/down.sh
# 지우는 것은 소유 표시(study-labs.dev/owner=cilium-week10)와 UID 조건이 맞는 객체, 소유 라벨과 기록된 ID가 맞는 컨테이너뿐이다.
# 맞지 않아 건너뛴 것이 있으면 끝에서 알리고 종료 코드 1로 끝난다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_cluster

RC=0
lab_restore_metadata advertisement || RC=1
if kubectl get crd ciliumbgpclusterconfigs.cilium.io >/dev/null 2>&1; then
  owned_delete ciliumbgpclusterconfig frr || RC=1
  owned_delete -f "$M/bgp.yaml" || RC=1
fi
if kubectl get crd ciliuml2announcementpolicies.cilium.io >/dev/null 2>&1; then
  owned_delete -f "$M/l2policy.yaml" || RC=1
fi
owned_delete -n default -f "$M/service-l2.yaml" -f "$M/service-bgp.yaml" -f "$M/app.yaml" || RC=1
owned_delete ciliumloadbalancerippool l2-pool bgp-pool || RC=1
rm_container w10-client || RC=1
rm_container w10-frr || RC=1
lab_restore_helm bgp || RC=1
lab_restore_helm l2 || RC=1

step "남은 것"
kubectl -n default get deploy,svc
kubectl get ciliumloadbalancerippool
kubectl -n kube-system get lease -o name | grep l2announce || echo "l2announce Lease 없음"
docker ps -a --filter "label=lab=cilium-w10" --format '{{.Names}} {{.Status}}'
(( RC == 0 )) || echo "건너뛰거나 복구하지 못한 것이 있다. 위 메시지를 확인한다" >&2
exit "$RC"
