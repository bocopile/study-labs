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
# [예상 - 미검증] Wireguard [cilium_wg0 (Pubkey: ..., Port: 51871, Peers: 2)]. 근거: 문서(노드 수 - 1), 노드 3개.
# 책 p300 출력은 3이다. 틀리면: 값을 그대로 기록하고 노드 수와 대조한다

step "장치"
docker exec "$NODE1" ip -d link show cilium_wg0
# [예상 - 미검증] link/none 과 wireguard. 근거: ARPHRD_NONE(Linux device.c). 틀리면: L3 장치라는 판단을 다시 확인한다

step "상태 JSON"
cilium status -o json | jq '.cilium_status[].encryption.wireguard.interfaces'
# [예상 - 미검증] listen-port 51871, name cilium_wg0, public-key, peer-count. 근거: wireguard_interface.go.
# 틀리면: 스키마 경로가 다르다. -o json 전체에서 wireguard 키를 찾는다

step "CiliumNode 의 공개키"
kubectl get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.metadata.annotations.network\.cilium\.io/wg-pub-key}{"\n"}{end}'
# [예상 - 미검증] 노드 3줄, 각 키가 그 노드의 public-key 와 같다. 근거: 문서, 책 p299~p300. 틀리면: 게시 경로가 다르다

step "debuginfo 의 peers ($NODE1)"
kubectl -n kube-system exec "$(agent_on "$NODE1")" -c cilium-agent -- cilium-dbg debuginfo --output json | jq .encryption
# [예상 - 미검증] listen-port, public-key 가 같고 peers 2개(블로그의 단일 노드 "비어 있다"와 다르다).
# 틀리면: peers 키가 없을 수 있다. 블로그는 채우는 조건을 확인하지 못했다
