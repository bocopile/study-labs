#!/usr/bin/env bash
# LAB-06-E1 (읽기 전용): KPR은 켜져 있고 호스트에 kube-proxy 규칙은 얼마나 있나? 선행: Cilium 설치
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"
LAB06_EXPECT_KPR=any   # 이 스크립트는 KPR 값을 읽어 보이는 것이 목적이라 값을 요구하지 않는다
require_env_a

step "Cilium 상태(본문: cilium status --wait)"
cilium status --wait

step "호스트의 KUBE-SEP 줄 수(본문과 같은 명령. 0이어도 grep -c의 종료 코드 1은 정상이다)"
RULES="$(sudo iptables-save)"
echo "iptables-save ok"
printf '%s\n' "$RULES" | grep -c KUBE-SEP || true
echo "0이 아니면 kube-proxy 계열 규칙이 따로 있다는 뜻이므로 Cilium status와 분리해서 해석한다"

step "KubeProxyReplacement Details"
STATUS="$(agent cilium-dbg status --verbose)"
sed -n '/KubeProxyReplacement Details/,/Annotations/p' <<<"$STATUS"
if grep -q 'Coverage: *Hostns-only' <<<"$STATUS"; then
  echo "주의: Coverage가 Hostns-only다. 이 구성이면 E4~E7을 패킷 경로 구성으로 읽는다(본문 표 참고)"
fi

step "ConfigMap(패턴 다섯 개. bpf-lb-sock은 접두 일치라 bpf-lb-sock-hostns-only 같은 키도 함께 나올 수 있다)"
lab_kube -n kube-system get configmap cilium-config -o yaml |
  grep -E "kube-proxy-replacement|bpf-lb-sock|enable-envoy-config|enable-sctp|enable-gateway-api:" ||
  echo "(일치하는 키 없음)"
echo "EXPECTED(소스와 문서에서 읽은 예측, 실행 결과 아님): Status True, Socket LB Enabled, Coverage Full, kube-proxy-replacement true, KUBE-SEP 0"
