#!/usr/bin/env bash
# 쓰기: kind 클러스터를 만들고 Cilium 을 설치한다.
# 사용: common/kind/up.sh <주차 폴더> [kind 설정=kind.yaml] [values=values.yaml]
source "$(dirname "$0")/lib.sh"
require_vm
[[ "$CLUSTER_NAME" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "잘못된 kind 이름"
state="$(kind_state_dir)"
exec 9>"$state/$CLUSTER_NAME.lock"
flock -x 9
dir="${1:?주차 폴더를 준다. 예: common/kind/up.sh week03}"
kind_cfg="$dir/${2:-kind.yaml}"
values="$dir/${3:-values.yaml}"
[[ -f "$kind_cfg" && -f "$values" ]] || die "$kind_cfg 또는 $values 가 없다"
clusters="$(kind get clusters)"
if grep -Fxq "$CLUSTER_NAME" <<<"$clusters"; then
  die "클러스터 $CLUSTER_NAME 이 이미 있다"
fi

step "kind 클러스터 $CLUSTER_NAME"
kind create cluster --name "$CLUSTER_NAME" --config "$kind_cfg"
(umask 077; kind_node_ids "$CLUSTER_NAME" | sort >"$state/$CLUSTER_NAME.nodes.tmp")
mv "$state/$CLUSTER_NAME.nodes.tmp" "$state/$CLUSTER_NAME.nodes"
require_context "$CLUSTER_NAME"
step "Cilium $CILIUM_VERSION 설치"
cilium install --version "$CILIUM_VERSION" --values "$values"
cilium status --wait
kubectl wait --for=condition=Ready node --all --timeout=180s
