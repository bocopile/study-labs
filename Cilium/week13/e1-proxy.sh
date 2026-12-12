#!/usr/bin/env bash
# LAB-13-E1 (읽기 전용): Envoy 배치와 L7 프록시 설정. 선행: common/kind/up.sh week13
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "DaemonSet 과 설정"
kubectl config current-context
kubectl get nodes -o wide
kubectl -n kube-system get ds,pod -o wide
kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.enable-l7-proxy}{" "}{.data.external-envoy-proxy}{"\n"}'
# [예상 - 미검증] 노드 3대, cilium 과 cilium-envoy DaemonSet, "true true"(책 p270, 차트 기본). 틀리면: helm get values cilium -n kube-system

step "CoreDNS 레이블"
kubectl -n kube-system get pod -l k8s-app=kube-dns --show-labels
# [예상 - 미검증] kind 의 CoreDNS 2개에 k8s-app=kube-dns. 틀리면: 정책의 toEndpoints 라벨을 바꿔야 한다

step "E4 에서 쓸 명령의 옵션"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg fqdn cache list --help
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg ip list --help
# [예상 - 미검증] --source, --endpoint, --matchpattern 옵션. 틀리면: E4 의 해당 명령을 고친다
