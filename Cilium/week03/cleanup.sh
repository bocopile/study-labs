#!/usr/bin/env bash
# LAB-03-E6 (삭제): 3주차 리소스를 지우고 Hubble Relay 를 끈다
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
M="$(cd "$(dirname "$0")" && pwd)/manifests"

# 스크립트로 만들었든 kubectl apply 로 직접 만들었든 3주차의 이름만 지운다.
# 소유 표시는 확인하지 않으므로 default 네임스페이스의 같은 이름 리소스도 지워진다.
lab_kube -n default delete cnp policy --ignore-not-found
lab_kube -n default delete --ignore-not-found -f "$M/unauthorized-client.yaml" -f "$M/nginx-service.yaml" \
  -f "$M/netshoot-client-pod.yaml" -f "$M/nginx-deployment.yaml"

pkill -f 'cilium hubble port-forward' || true
lab_restore_helm hubble   # e5 스크립트로 켰으면 이전 값으로 되돌린다
if [[ -n "$(lab_kube -n kube-system get deployment hubble-relay --ignore-not-found -o name)" ]]; then
  cilium hubble disable   # 직접 켠 경우
fi

lab_kube -n default get deployment,pod,service,cnp
# [예상 - 미검증] 기본 kubernetes 서비스만 남는다
