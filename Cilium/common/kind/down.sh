#!/usr/bin/env bash
# 쓰기(삭제): 이 저장소가 만든 kind 클러스터 하나를 지운다. 사용: common/kind/down.sh [이름]
source "$(dirname "$0")/lib.sh"
require_vm
name="${1:-$CLUSTER_NAME}"
[[ "$name" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "잘못된 kind 이름"
state="$(kind_state_dir)"
exec 9>"$state/$name.lock"
flock -x 9
clusters="$(kind get clusters)"
grep -Fxq "$name" <<<"$clusters" || exit 0
kind_owned "$state" "$name" || die "$name 의 생성 기록과 현재 노드 ID가 일치하지 않는다"
kind delete cluster --name "$name"
rm "$state/$name.nodes"
kind get clusters
