#!/usr/bin/env bash
# (삭제): e4 의 Pod 와 캡처 컨테이너를 지우고 암호화 설정을 변경 전 값으로 복구한다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

cap="$(docker ps -aq --filter 'name=^/w14-cap$' --filter 'label=lab=cilium-w14')"
[[ -z "$cap" ]] || docker rm -f "$cap" >/dev/null
owned_delete -f "$W14/manifests/web.yaml" -f "$W14/manifests/client.yaml" -f "$W14/manifests/client-host.yaml"
lab_restore_helm wireguard
step "잔여 확인"
cilium status
kubectl get pod
docker exec "$NODE1" ip link show cilium_wg0 2>&1 || true   # 원래 값으로 복구한 뒤 장치 상태를 기록한다
