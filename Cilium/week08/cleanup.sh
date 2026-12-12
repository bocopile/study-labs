#!/usr/bin/env bash
# 8주차 (삭제, 원복): 중간에 끊긴 실습이 남긴 것을 지우고 Helm 값을 되돌린다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

rm_container w8-frr; rm_container w8-client
for f in lrp-app traffic-distribution dsr-app; do owned_delete -n default -f "$M/$f.yaml"; done
kubectl get crd ciliumlocalredirectpolicies.cilium.io >/dev/null 2>&1 && owned_delete -f "$M/lrp-policy.yaml"
if kubectl get crd ciliumbgpclusterconfigs.cilium.io >/dev/null 2>&1; then
  owned_delete ciliumbgpclusterconfig frr
  owned_delete -n default -f "$M/maglev.yaml"
fi
restore_maglev_labels
for key in maglev-bgp dsr maglev xdp lrp; do lab_restore_helm "$key"; done
kubectl -n default get pod,svc
helm -n kube-system get values cilium
# [예상 - 미검증] default 에 kubernetes 서비스만 남는다
