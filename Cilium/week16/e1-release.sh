#!/usr/bin/env bash
# LAB-16-E1 (읽기 전용): Helm 릴리스, 값, CRD, 롤링 설정, bpf 파일시스템. 선행: CILIUM_VERSION=1.19.11 common/kind/up.sh week16 (본문 순서는 e5 다음, 1.19.11 에서)
# 출력에 Helm 값이 나온다. 이 실습의 값은 week16/values.yaml 과 CLI 가 정한 것이다. 실제 클러스터에서는 값에 인증 정보가 있을 수 있으니 공유 전에 week16/mask.sh 를 거친다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$FROM_VERSION" "$TO_VERSION"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT

step "릴리스와 값"
cilium version
kubectl -n kube-system get secret -l owner=helm,name=cilium
helm list -n kube-system --filter cilium
helm get values -n kube-system cilium
helm get values -n kube-system cilium -a >"$t/all-values.yaml"
head -n 20 "$t/all-values.yaml"
step "CRD"
kubectl get crd | grep cilium.io
step "교체 전략과 bpf-maps"
kubectl -n kube-system get ds cilium -o jsonpath='{.spec.updateStrategy}{"\n"}'
kubectl -n kube-system get ds cilium -o jsonpath='{.spec.template.spec.volumes[?(@.name=="bpf-maps")].hostPath.path}{"\n"}'
step "노드의 bpf 파일시스템"
docker exec kind-worker findmnt /sys/fs/bpf
found="$(docker exec kind-worker sh -c "find /sys/fs/bpf -maxdepth 3 -name 'cilium*'")"
head -n 10 <<<"$found"
