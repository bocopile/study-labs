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
# [예상 - 미검증] sh.helm.release.v1.cilium.* Secret 이 보인다(CLI 설치도 Helm 릴리스). 값은 week16/values.yaml 계열이라 블로그의 clusterPoolIPv4PodCIDRList 는 없다(ipam.mode=kubernetes)
step "CRD"
kubectl get crd | grep cilium.io
# [예상 - 미검증] 여러 개
step "교체 전략과 bpf-maps"
kubectl -n kube-system get ds cilium -o jsonpath='{.spec.updateStrategy}{"\n"}'
kubectl -n kube-system get ds cilium -o jsonpath='{.spec.template.spec.volumes[?(@.name=="bpf-maps")].hostPath.path}{"\n"}'
# [예상 - 미검증] RollingUpdate maxUnavailable 2, /sys/fs/bpf
step "노드의 bpf 파일시스템"
docker exec kind-worker findmnt /sys/fs/bpf
docker exec kind-worker sh -c "find /sys/fs/bpf -maxdepth 3 -name 'cilium*' | head"
# [예상 - 미검증] 종류 bpf. 틀리면: 마운트 안 됨. find 가 비면 항목이 더 깊을 수 있다
