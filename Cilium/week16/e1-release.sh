#!/usr/bin/env bash
# LAB-16-E1 (읽기 전용): Helm 릴리스, 값, CRD, 롤링 설정, bpf 파일시스템. 선행: common/kind/up.sh week16
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "릴리스와 값"
cilium version
kubectl -n kube-system get secret -l owner=helm,name=cilium
helm list -n kube-system --filter cilium
helm get values -n kube-system cilium
helm get values -n kube-system cilium -a | head -n 20
step "CRD"
kubectl get crd | grep cilium.io
step "교체 전략과 bpf-maps"
kubectl -n kube-system get ds cilium -o jsonpath='{.spec.updateStrategy}{"\n"}'
kubectl -n kube-system get ds cilium -o jsonpath='{.spec.template.spec.volumes[?(@.name=="bpf-maps")].hostPath.path}{"\n"}'
step "노드의 bpf 파일시스템"
docker exec kind-worker findmnt /sys/fs/bpf
docker exec kind-worker sh -c "find /sys/fs/bpf -maxdepth 3 -name 'cilium*' | head"
