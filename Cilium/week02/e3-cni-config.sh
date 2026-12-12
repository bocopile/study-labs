#!/usr/bin/env bash
# LAB-02-E3. 이 VM의 CNI 설정 파일은 무엇인가?
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
require_context

# 명령 목적: 대상 클러스터를 확인하고 에이전트 파드가 호스트에서 마운트하는 CNI 설정 경로를 변수에 받는다
kubectl config current-context
CNI_DIR=$(kubectl -n kube-system get daemonset cilium \
  -o jsonpath='{.spec.template.spec.volumes[?(@.name=="etc-cni-netd")].hostPath.path}')
echo "$CNI_DIR"

[[ -n "$CNI_DIR" ]] || die "etc-cni-netd 호스트 경로가 비어 있다"

# 명령 목적: 그 디렉터리의 파일 목록과 Cilium 파일의 내용을 읽는다
sudo ls -l "$CNI_DIR"
sudo cat "$CNI_DIR/05-cilium.conflist" || die "ls 출력에서 실제 Cilium 파일 이름을 확인한다"
