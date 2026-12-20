#!/usr/bin/env bash
# LAB-12-E8~E15 정리 (환경 B, 삭제). 소유 표시(study-labs.dev/owner=cilium-w12)가 있고 조회한 UID와 resourceVersion이 같은 객체만 지운다.
# 지우는 것: 클러스터 전체 정책 clusterwide-metrics와 kube-api-deny, kube-system의 정책 coredns, 네임스페이스 w12-book과 metrics(안의 Pod, 정책, Deployment 포함).
# 소유 표시가 없는 같은 이름의 객체는 건너뛰고 알린다. 클러스터 전체를 지우려면 common/kind/down.sh 를 쓴다(생성 기록의 노드 ID가 맞을 때만 지운다).
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_book_env

owned_delete ccnp clusterwide-metrics kube-api-deny
owned_delete -n kube-system cnp coredns
for ns in "$NS_BOOK" "$NS_METRICS"; do
  owned_delete namespace "$ns"
done

step "남은 것"
kubectl get ns "$NS_BOOK" "$NS_METRICS" --ignore-not-found
kubectl get ccnp --ignore-not-found
kubectl -n kube-system get cnp --ignore-not-found
remaining="$(kubectl get ns "$NS_BOOK" "$NS_METRICS" --ignore-not-found -o name)"
[[ -z "$remaining" ]] || die "네임스페이스가 남아 있다: $remaining (소유 표시가 없거나 삭제 중일 수 있다)"
echo "클러스터 전체 정리는 common/kind/down.sh"
