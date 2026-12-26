#!/usr/bin/env bash
# LAB-05-E4 (읽기 전용): 라우팅 모드, attach 방식, host routing 줄과 설정 맵 키는 무엇인가?
# 환경 A(k3s cilium-lab). 선행: Cilium 설치. kind용 변형은 week05/extra/e4-mode.sh(환경 B)이며 설정 맵 grep 키가 다르다(monitor-aggregation 없음).
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context

step "에이전트 상태: Routing, Attach Mode, Masquerading"
status="$(lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --verbose)"
grep -E 'Routing|Attach Mode|Masquerading' <<<"$status" || echo "(해당 줄 없음)"
# 예상(미실행): (줄 순서와 공백은 다를 수 있다)
#   Routing:       Network: Tunnel [vxlan]   Host: Legacy
#   Attach Mode:   TCX
#   Masquerading:  IPTables [IPv4: Enabled, IPv6: Disabled]

step "설정 맵 키"
cm="$(lab_kube -n kube-system get cm cilium-config -o yaml)"
grep -E 'routing-mode|tunnel-protocol|enable-tcx|enable-endpoint-routes|auto-direct-node-routes|ipv4-native-routing-cidr|enable-host-legacy-routing|monitor-aggregation' <<<"$cm" ||
  echo "(해당 키 없음)"
# 예상(미실행): routing-mode: tunnel, tunnel-protocol: vxlan, monitor-aggregation: medium. 나머지 키는 없을 수 있다

step "커널"
uname -r
# 예상(미실행): 커널 버전 한 줄. TCX로 붙으려면 6.6 이상이어야 한다

step "판정 근거"
echo "OBSERVED: $(grep -E 'Host:' <<<"$status" | head -n 1 | sed 's/^ *//' || true)"
echo "EXPECTED(차트 기본값과 설치 값 파일에서 읽은 예상, 실행 결과 아님): Network Tunnel [vxlan], Host Legacy(bpf.masquerade 기본 꺼짐이라는 추정), Attach Mode TCX, monitor-aggregation medium"
echo "설정 맵에 없는 키는 차트가 행을 쓰지 않은 것일 수 있다. 값이 예상과 다르면 실제 값을 기록하고 본문의 해당 줄을 고친다"
