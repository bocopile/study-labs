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
# [예상 - 미검증] 호스트 경로가 하나 나온다. 책 p20의 기본 경로는 /etc/cni/net.d이나 k3s에서 같은지는 확인하지 못했다. 근거: 차트 daemonset.yaml의 etc-cni-netd 볼륨. 틀리면: 다른 경로여도 오류가 아니고 아래 명령은 그 경로를 쓴다. 빈 값이면 볼륨 이름이 다른 것이므로 중단한다.

[[ -n "$CNI_DIR" ]] || die "etc-cni-netd 호스트 경로가 비어 있다"

# 명령 목적: 그 디렉터리의 파일 목록과 Cilium 파일의 내용을 읽는다
sudo ls -l "$CNI_DIR"
sudo cat "$CNI_DIR/05-cilium.conflist" || die "ls 출력에서 실제 Cilium 파일 이름을 확인한다"
# [예상 - 미검증] 파일 이름은 05-cilium.conflist이고 plugins[0].type은 cilium-cni, cniVersion은 1.0.0이다. 근거: v1.20.5 config.go 103줄, 책 p20. 틀리면: cat이 실패하면 ls 결과에서 Cilium 파일의 실제 이름을 찾는다. 이름이 05-cilium.conf면 4장 표기가 맞거나 소스 대조가 틀린 것이다. cniVersion이 1.0.0이 아니면 사용자가 지정한 설정 파일을 쓰는 설치일 수 있으므로 미판정으로 둔다.
# [예상 - 미검증] 05-cilium.conf.cilium_bak 파일이 있으면 옛 이름 05-cilium.conf를 Cilium이 개명한 것이다. 근거: config.go 454~459줄. 이 이름이 아닌 .cilium_bak 파일은 다른 CNI의 파일일 수 있으므로 원인을 단정하지 않는다. 없어도 오류가 아니다.
