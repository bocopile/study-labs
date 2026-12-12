#!/usr/bin/env bash
# LAB-12-E12 (쓰기, kube-system 의 CoreDNS 정책과 클러스터 전체 deny, 책 p258~261, p265). 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
cleanup() {
  owned_delete -n kube-system cnp coredns
  owned_delete ccnp kube-api-deny
}
trap cleanup EXIT
cleanup
owned_delete -n "$NS_BOOK" cnp
api="https://kubernetes.default.svc/version"
dns() { kubectl -n "$NS_BOOK" exec test -- dig +time=2 +tries=1 kubernetes.default.svc.cluster.local; }

step "entity 로 CoreDNS 정책 (cluster, kube-apiserver, world)"
expect allow "test -> apiserver (정책 전)" http "$NS_BOOK" test "$api"
owned_apply -f "$M/coredns.yaml"
kubectl -n kube-system wait --for=condition=Valid cnp/coredns --timeout=60s
expect allow "test -> CoreDNS 53" dns
expect allow "test -> 외부 이름 해석(CoreDNS 가 world:53 으로 나간다)" kubectl -n "$NS_BOOK" exec test -- sh -c 'dig +time=3 +tries=1 +short cilium.io | grep -q .'
# [예상 - 미검증] 둘 다 allow. 틀리면: 뒤 행만 실패하면 노드의 상위 resolver 가 world 로 분류되지 않는 것일 수 있다(kind 에서 미확인)

step "kube-apiserver 를 막는 deny"
owned_apply -f "$M/kube-api-deny.yaml"
expect deny  "test -> apiserver" http "$NS_BOOK" test "$api"
expect allow "test -> CoreDNS 53 (다른 egress 는 유지)" dns
# [예상 - 미검증] 표와 같다. enableDefaultDeny.egress=false 라 apiserver 만 막힌다(책 p265). 틀리면: apiserver identity 라벨을 cilium-dbg identity list 로 본다
verdict
