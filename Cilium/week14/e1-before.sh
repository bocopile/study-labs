#!/usr/bin/env bash
# LAB-14-E1 (읽기 전용): 켜기 전 커널과 장치. 선행: common/kind/up.sh week14
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

step "커널과 모듈 (kind 노드는 VM 커널을 함께 쓴다)"
uname -r
modinfo wireguard || echo "modinfo 실패(exit=$?)"
grep CONFIG_WIREGUARD "/boot/config-$(uname -r)" || true
# [중지 조건] 둘 다 없으면 e2 로 가지 않는다

step "켜기 전 장치 (노드 안)"
for n in "$NODE1" "$NODE2"; do
  echo "-- $n"
  docker exec "$n" ip link show cilium_wg0 2>&1 || true
done

step "upgrade 옵션과 상태"
cilium upgrade --help | grep -- '--reuse-values'
cilium status
# [중지 조건] --reuse-values 줄이 없으면 e2 로 가지 않는다
