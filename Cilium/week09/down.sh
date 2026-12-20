#!/usr/bin/env bash
# LAB-09-E9 (정리, 쓰기·삭제): 이 주차의 kind 클러스터(red, green, blue)만 지운다. Cilium/ 에서 실행한다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
require_vm
guard_names
# 지우기 전 확인은 common/kind/down.sh 가 한다: 생성 때 적어 둔 노드 Docker ID가 현재와 같을 때만 지운다
for c in $CLUSTERS; do
  "$W09/../common/kind/down.sh" "$c"
done
