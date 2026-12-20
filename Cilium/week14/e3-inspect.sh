#!/usr/bin/env bash
# LAB-14-E3 (읽기 전용, 환경 B): 켠 뒤 상태 줄, 장치, JSON, 어노테이션. 선행: e2
# 로그에는 공개키 앞 6자와 peer 값의 요약만 남긴다(공유 로그 마스킹). debuginfo 전체와 키 전체는 이 스크립트가 출력하지 않는다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_wg_on

step "상태 줄 (Pubkey 는 앞 6자)"
for n in "${CLUSTER_NAME}-control-plane" "$NODE1" "$NODE2"; do
  echo "-- $n"
  kubectl -n kube-system exec "$(agent_on "$n")" -c cilium-agent -- cilium-dbg status | grep Encryption | mask_pubkey
done

step "장치"
docker exec "$NODE1" ip -d link show cilium_wg0

step "상태 JSON (공개키 앞 6자, endpoint 와 allowed-ips 는 개수)"
cilium status -o json | jq "[.cilium_status[].encryption.wireguard.interfaces[]?] | $WG_IFACE_JQ"

step "CiliumNode 의 공개키 (앞 6자)"
kubectl get ciliumnode -o json |
  jq -r '.items[] | [.metadata.name, ((.metadata.annotations["network.cilium.io/wg-pub-key"] // "(없음)")[0:6] + "…")] | @tsv'

step "debuginfo 의 peers ($NODE1, 요약)"
kubectl -n kube-system exec "$(agent_on "$NODE1")" -c cilium-agent -- cilium-dbg debuginfo --output json |
  jq "[.encryption.wireguard.interfaces[]?] | $WG_IFACE_JQ"
