#!/usr/bin/env bash
# LAB-05-E5 (읽기 전용): 장치별 attach 목록은 본문 표와 같은가?
# 환경 A(k3s cilium-lab). 선행: week05/e1-pods.sh(lxc 장치 필요). 에이전트 컨테이너에 bpftool이 없으면 VM의 sudo bpftool로 돌아간다.
# kind용 변형은 week05/extra/e5-attach.sh(환경 B)이며 VM 쪽 대체 경로가 없다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context
require_pods

step "에이전트 컨테이너의 bpftool net show"
out=""
if out="$(lab_kube -n kube-system exec ds/cilium -c cilium-agent -- bpftool net show 2>&1)"; then
  where="에이전트 컨테이너"
else
  echo "에이전트 컨테이너에서 실패: $out"
  step "VM 셸의 sudo bpftool net show"
  command -v bpftool >/dev/null || die "VM에도 bpftool이 없다. 이 항목은 미확인으로 닫는다"
  sudo -n true 2>/dev/null || die "sudo를 암호 없이 쓸 수 없다"
  out="$(sudo -n bpftool net show)" || die "bpftool net show가 두 경로 모두 실패했다. 이 항목은 미확인으로 닫는다"
  where="VM 셸"
fi
echo "$out"
# 예상(미실행): 장치마다 붙은 프로그램 이름. TCX면 tcx/ingress, tcx/egress로 표시된다
#   lxc<..>        ingress cil_from_container
#   cilium_host    ingress cil_to_host,       egress cil_from_host
#   cilium_vxlan   ingress cil_from_overlay,  egress cil_to_overlay
#   물리 장치      ingress cil_from_netdev,   egress cil_to_netdev

step "판정 근거(이름이 목록에 있는지만 센다. 장치와 방향 대조는 위 출력을 본문 표와 직접 맞춘다)"
echo "출력 위치: $where"
for prog in cil_from_container cil_to_container cil_to_host cil_from_host cil_from_netdev cil_to_netdev cil_from_overlay cil_to_overlay; do
  if grep -q "$prog" <<<"$out"; then echo "있음: $prog"; else echo "없음: $prog"; fi
done
echo "EXPECTED(본문 표, 실행 결과 아님): cil_to_container는 endpoint routes가 꺼져 있으면 없을 수 있고, 나머지는 설정에 따라 있다. cil_to_netdev는 kube-proxy replacement에서 있을 것으로 기대한다"
echo "lxc_health는 health endpoint의 호스트 쪽 장치이고 Pod의 짝이 아니다"
