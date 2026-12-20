#!/usr/bin/env bash
# LAB-13-E1 (읽기 전용, 환경 B): Envoy 배치와 L7 프록시 설정. 선행: common/kind/up.sh week13
# L7 프록시가 꺼져 있어도 이 스크립트는 값을 보여 주는 것이 목적이라 노드 수와 차트 버전만 확인한다(require_env_b).
# 출력에 노드와 파드의 내부 IP가 들어간다. 공유할 때는 README의 비식별화 표를 따른다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b

step "DaemonSet 과 설정"
kubectl config current-context
kubectl get nodes -o wide
kubectl -n kube-system get ds,pod -o wide
kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.enable-l7-proxy}{" "}{.data.external-envoy-proxy}{"\n"}'

step "CoreDNS 레이블"
kubectl -n kube-system get pod -l k8s-app=kube-dns --show-labels

step "E4 에서 쓸 명령의 옵션"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg fqdn cache list --help
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg ip list --help
