#!/usr/bin/env bash
# LAB-14-E3 (읽기 전용): 켠 뒤 상태 줄, 장치, JSON, 어노테이션. 선행: e2
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context
wg_on || die "암호화가 꺼져 있다 (e2 먼저)"

step "상태 줄"
for n in "${CLUSTER_NAME}-control-plane" "$NODE1" "$NODE2"; do
  echo "-- $n"
  kubectl -n kube-system exec "$(agent_on "$n")" -c cilium-agent -- cilium-dbg status | grep Encryption
done

step "장치"
docker exec "$NODE1" ip -d link show cilium_wg0

step "상태 JSON"
cilium status -o json | jq '.cilium_status[].encryption.wireguard.interfaces'

step "CiliumNode 의 공개키"
kubectl get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.metadata.annotations.network\.cilium\.io/wg-pub-key}{"\n"}{end}'

step "debuginfo 의 peers ($NODE1)"
kubectl -n kube-system exec "$(agent_on "$NODE1")" -c cilium-agent -- cilium-dbg debuginfo --output json | jq .encryption
