#!/usr/bin/env bash
# LAB-03-E2 (읽기 전용): kube-proxy 대체 값은 누가 정했나?
# 블로그의 원래 질문은 k3s VM(cilium-lab) 전용이다. kind 에는 kube-proxy 가 있으므로 대조군으로 본다.
source "$(dirname "$0")/../../common/kind/lib.sh"
LAB_OWNER=cilium-w03-kind
record "$0" "$@"
require_context

step "kube-proxy DaemonSet"
kubectl -n kube-system get daemonset kube-proxy
# [예상 - 미검증] 존재한다

step "에이전트가 보고하는 값"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep KubeProxyReplacement
# [예상 - 미검증] False (k3s VM 기록의 True 와 다르다). 틀리면: cilium config view 의 kube-proxy 관련 줄을 본다

step "같은 감지를 설치 없이 다시 계산"
# [중지 조건] --dry-run-helm-values 를 빼면 실제 설치 명령이 된다
cilium install --version "$CILIUM_VERSION" --values "$(dirname "$0")/values.yaml" --dry-run-helm-values
# [예상 - 미검증] kube-proxy 를 찾아 kubeProxyReplacement 를 켜지 않는다. 틀리면: 감지 로그 줄을 기록한다
