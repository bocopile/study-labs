#!/usr/bin/env bash
# (삭제): week11 스크립트가 만든 것만 지우고 저장한 변경 전 설정을 복구한다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_week11 loose

if kubectl get crd ciliumegressgatewaypolicies.cilium.io >/dev/null 2>&1; then
  owned_delete ciliumegressgatewaypolicy hr-egress sales-egress
fi
owned_delete -f "$W11/manifests/bw-pods.yaml" -f "$W11/manifests/client-pod.yaml"
for t in hr sales; do owned_delete namespace "$t"; done
for n in kind-worker3 kind-worker4; do restore_egress_ip "$n"; done
lab_restore_metadata egress-hr
lab_restore_metadata egress-sales
# 라벨이 같아도 생성 때 적어 둔 컨테이너 ID 가 맞을 때만 지운다
RC=0
for c in cilium-echo cilium-echo2 cilium-echo-dump; do remove_container "$c" || RC=1; done
for key in bandwidth nonmasq-hang nonmasq-list egress; do lab_restore_helm "$key"; done

step "잔여 확인"
masq_line
kubectl get pod -A | grep -E 'client|bw-' || echo "(시험 Pod 없음)"
docker ps -a --filter "label=$LABEL"
exit "$RC"
