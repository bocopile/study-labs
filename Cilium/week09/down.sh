#!/usr/bin/env bash
# 쓰기(삭제): 이 주차의 kind 클러스터(red, green, blue)만 지운다. Cilium/ 에서 실행한다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
require_vm
for c in $CLUSTERS; do
  "$W09/../common/kind/down.sh" "$c"
done
