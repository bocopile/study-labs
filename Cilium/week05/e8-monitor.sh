#!/usr/bin/env bash
# LAB-05-E8 (읽기 전용, ping 트래픽만 만든다): 같은 노드 ping의 monitor --type trace 출력에 요청과 응답의 -> endpoint 줄이 있는가?
# 환경 A(k3s cilium-lab). 선행: week05/e1-pods.sh. kind용 변형은 week05/extra/e8-monitor.sh(환경 B)이며 endpoint ID 두 개로 grep한다.
# 본문은 /tmp/w05-monitor.txt에 쓰고 이 스크립트는 임시 디렉터리를 써서 끝에 지운다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context
require_pods

step "monitor-aggregation 설정과 endpoint ID"
lab_kube -n kube-system get cm cilium-config -o yaml | grep -E '^  monitor-aggregation' || echo "(설정 맵에 monitor-aggregation 키 없음)"
lab_kube -n default get ciliumendpoint pod-a pod-b \
  -o jsonpath='{range .items[*]}{.metadata.name}{" endpoint ID "}{.status.id}{"\n"}{end}'
# 예상(미실행): monitor-aggregation: medium, "pod-a endpoint ID <A>", "pod-b endpoint ID <B>"
A_ID="$(lab_kube -n default get ciliumendpoint pod-a -o jsonpath='{.status.id}')"
B_ID="$(lab_kube -n default get ciliumendpoint pod-b -o jsonpath='{.status.id}')"
[[ "$A_ID" =~ ^[0-9]+$ && "$B_ID" =~ ^[0-9]+$ ]] || die "CiliumEndpoint에서 endpoint ID를 읽지 못했다"

step "monitor를 20초 켜고 ping"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- timeout 20 cilium-dbg monitor --type trace >"$tmp/mon" 2>&1 &
mon=$!
for _ in $(seq 30); do
  grep -qE 'Listening|Ctrl-C' "$tmp/mon" 2>/dev/null && break
  sleep 0.5
done
grep -qE 'Listening|Ctrl-C' "$tmp/mon" || { echo "monitor 시작 줄을 확인하지 못했다. 본문처럼 5초 더 기다린다"; sleep 5; }
lab_kube -n default exec pod-a -- ping -c 3 "$(lab_kube -n default get pod pod-b -o jsonpath='{.status.podIP}')"
wait "$mon" || true   # timeout이 끝내므로 종료 코드 124가 정상이다
grep 'endpoint' "$tmp/mon" | head -n 40 || true
# 예상(미실행): 요청은 pod-b의 ID, 응답은 pod-a의 ID로 전달된다. 집계 때문에 ping 세 번보다 줄이 적을 수 있다
#   -> endpoint <B> flow 0x.. , identity ..->.. state new ifindex lxc<..> orig-ip <pod-a IP>: <pod-a IP> -> <pod-b IP> EchoRequest
#   -> endpoint <A> flow 0x.. , identity ..->.. state reply ifindex lxc<..> orig-ip <pod-b IP>: <pod-b IP> -> <pod-a IP> EchoReply

step "판정 근거"
echo "OBSERVED: pod-a ID=$A_ID, pod-b ID=$B_ID"
echo "EXPECTED(소스 읽기 기준, 실행 결과 아님): 요청은 pod-b ID, 응답은 pod-a ID가 붙은 -> endpoint 줄. 기본값 medium은 보낸 쪽(<- endpoint) 이벤트를 내지 않는다(bpf/lib/trace.h emit_trace_notify)"
if grep -qE -e "-> endpoint $A_ID([^0-9]|$)" "$tmp/mon" && grep -qE -e "-> endpoint $B_ID([^0-9]|$)" "$tmp/mon"; then
  echo "판정: 요청과 응답이 각각 목적지 Pod로 전달됐다"
else
  echo "판정 보류: 두 줄 중 하나 이상이 없다. monitor-aggregation 값과 줄 수(집계 때문에 패킷마다 줄이 나오지 않을 수 있다)를 먼저 본다"
  echo "(원본 앞부분)"; head -n 20 "$tmp/mon"
fi
