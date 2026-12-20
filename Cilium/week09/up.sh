#!/usr/bin/env bash
# LAB-09-E0 (준비, 쓰기): 클러스터를 CLUSTERS 순서로 만들고 Cilium 을 설치한다(메시는 켜지 않는다). Cilium/ 에서 실행한다.
# 한 클러스터를 만들 때마다 메모리를 출력한다. 모자라면 CLUSTERS="red green" 으로 줄이고 README 에 적는다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_vm
guard_names
cd "$W09/.."

mem() {
  step "메모리: $1"
  free -h
  docker stats --no-stream --format '{{.Name}}\t{{.MemUsage}}'
}

mem "시작 전"
for c in $CLUSTERS; do
  if kind get clusters 2>/dev/null | grep -qx "$c"; then
    echo "$c 는 이미 있다. 건너뛴다"
  else
    CLUSTER_NAME="$c" common/kind/up.sh week09 kind.yaml "values-$c.yaml"
  fi
  mem "$c 생성 뒤"
done
kubectl config use-context kind-red
