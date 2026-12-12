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
# [예상 - 미검증] 모듈 정보가 나오거나 CONFIG_WIREGUARD=y. 근거: 문서 요건(Linux 5.6 이상, WireGuard 지원).
# [중지 조건] 둘 다 없으면 e2 로 가지 않는다

step "켜기 전 장치 (노드 안)"
for n in "$NODE1" "$NODE2"; do
  echo "-- $n"
  docker exec "$n" ip link show cilium_wg0 2>&1 || true
done
# [예상 - 미검증] "does not exist". 근거: 장치 이름은 소스 상수이고 켜기 전이다. 틀리면: 이전 실습의 잔재다

step "upgrade 옵션과 상태"
cilium upgrade --help | grep -- '--reuse-values'
cilium status
# [중지 조건] --reuse-values 줄이 없으면 e2 로 가지 않는다
