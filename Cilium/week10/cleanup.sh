#!/usr/bin/env bash
# 10주차 (삭제, 원복): L2, BGP 자원과 컨테이너를 지우고 Helm 값을 되돌린다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

lab_restore_metadata advertisement
rm_container w10-client; rm_container w10-frr
if kubectl get crd ciliumbgpclusterconfigs.cilium.io >/dev/null 2>&1; then
  owned_delete ciliumbgpclusterconfig frr
  owned_delete -f "$M/bgp.yaml"
fi
if kubectl get crd ciliuml2announcementpolicies.cilium.io >/dev/null 2>&1; then
  owned_delete -f "$M/l2policy.yaml"
fi
owned_delete -n default -f "$M/service-l2.yaml" -f "$M/service-bgp.yaml" -f "$M/app.yaml"
owned_delete ciliumloadbalancerippool l2-pool bgp-pool
lab_restore_helm bgp
lab_restore_helm l2
kubectl -n default get deploy,svc
kubectl get ciliumloadbalancerippool
kubectl -n kube-system get lease -o name | grep l2announce || echo "l2announce Lease 없음"
# [예상 - 미검증] 만든 것이 없고 Lease 도 없다. Lease 가 지워지는 시점은 확인하지 못했다
