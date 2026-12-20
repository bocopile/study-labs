#!/usr/bin/env bash
# 쓰기: 단일 노드 k3s 에 Cilium 을 설치한다. VM 생성 때(provision)와 단계별 실습이 함께 쓴다.
# 사용(VM 안): bash common/install-cilium.sh
set -euo pipefail
[[ "$(hostname -s)" == lima-* ]] || { echo "중단: Lima VM 안에서 실행한다" >&2; exit 1; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
# helm 은 cwd 에 "cilium" 이름의 파일이 있으면 저장소 차트 대신 로컬 차트로 읽는다(provision 임시 디렉터리에 cilium CLI 가 있다). cwd 를 고정한다.
cd /
helm install cilium cilium --repo https://helm.cilium.io --version 1.20.5 \
  --namespace kube-system -f "$root/vm/cilium-lab-values.yaml"
