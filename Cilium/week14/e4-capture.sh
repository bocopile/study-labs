#!/usr/bin/env bash
# LAB-14-E4 (쓰기: Pod 3개, 암호화 켜기, 캡처 컨테이너): 암호화 전, 후, hostNetwork 의 노드 사이 캡처
# 선행: common/kind/up.sh week14, 암호화가 꺼진 상태(e2 를 했다면 cleanup.sh 먼저). 끝나면 cleanup.sh
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

step "시작 상태"
kubectl get nodes
wg_on && die "암호화가 이미 켜져 있다. 양성 대조군이 성립하지 않는다 (week14/cleanup.sh)"
for p in web client client-host; do
  kubectl get pod "$p" >/dev/null 2>&1 && die "Pod $p 가 이미 있다 (week14/cleanup.sh)"
done

step "서로 다른 노드에 서버와 클라이언트"
owned_apply -f "$W14/manifests/web.yaml" -f "$W14/manifests/client.yaml"
kubectl wait --for=condition=Ready pod/web pod/client --timeout=120s
kubectl get pod web client -o wide
web_ip="$(kubectl get pod web -o jsonpath='{.status.podIP}')"

# kind 네트워크의 브리지. 책 04-packet-capture.sh 의 network_interface 필드는 Docker 출력에 없어 ID 로 만든다
bridge="br-$(docker network inspect -f '{{.Id}}' kind | cut -c1-12)"
ip link show "$bridge" >/dev/null || die "브리지 $bridge 가 없다"
evidence="$(evidence_dir)"
out="$(mktemp -d "$evidence/w14-pcap-XXXXXX")"
cap_id=
trap '[[ -z "$cap_id" ]] || docker rm -f "$cap_id" >/dev/null' EXIT

# 세 단계가 같은 필터를 쓴다. $1 단계 이름
cap_start() {
  cap_id="$(docker create --name w14-cap --label lab=cilium-w14 --network host --privileged -v "$out:/cap" "$NETSHOOT" \
    tcpdump -Z root -i "$bridge" -s0 -U -w "/cap/$1.pcap" 'tcp port 80 or udp port 51871')"
  docker start "$cap_id" >/dev/null
  for _ in $(seq 20); do docker logs "$cap_id" 2>&1 | grep -q 'listening on' && return 0; sleep 1; done
  die "캡처가 시작되지 않았다"
}
read_cap() { docker run --rm -v "$out:/cap:ro" "$NETSHOOT" tcpdump -r "/cap/$1.pcap" "${@:2}" 2>/dev/null; }
cap_stop() {
  sleep 2   # 마지막 패킷이 파일에 쓰이는 시간
  docker stop "$cap_id" >/dev/null
  docker rm "$cap_id" >/dev/null
  cap_id=
  echo "[$1] 토큰이 든 줄: $(read_cap "$1" -nn -A | grep -c MYSECRETTOKEN || true)"
  echo "[$1] tcp 80 패킷: $(read_cap "$1" -nn 'tcp port 80' | wc -l)"
  echo "[$1] udp 51871 패킷: $(read_cap "$1" -nn 'udp port 51871' | wc -l)"
  read_cap "$1" -lAn | grep Bearer || true
  read_cap "$1" -vXXn -c 3 'udp port 51871' || true
}
req() { kubectl exec "$1" -- curl -s -m 10 -o /dev/null -w "$1 %{http_code}\n" -H "Authorization: Bearer MYSECRETTOKEN" "http://$web_ip" || echo "$1 exit=$?"; }
peers() {
  kubectl -n kube-system exec "$(agent_on "$NODE2")" -c cilium-agent -- cilium-dbg debuginfo --output json |
    jq '.encryption.wireguard.interfaces[].peers'
}

step "1단계: 끈 상태 (양성 대조군)"
cap_start before
req client
cap_stop before
# [예상 - 미검증] HTTP 200, 토큰 줄 1 이상, udp 51871 은 0. 근거: 책 p301~p302.
# 틀리면: 토큰이 안 보이면 캡처 지점이 잘못됐다. 2단계의 "안 보임"은 의미가 없다

step "암호화 켜기"
set_wireguard true
kubectl get ciliumnode "$NODE1" -o jsonpath='{"NODE1 공개키: "}{.metadata.annotations.network\.cilium\.io/wg-pub-key}{"\n"}'

step "2단계: 켠 뒤. 요청 전 peer 값"
peers
cap_start after
req client
cap_stop after
step "요청 뒤 peer 값"
peers
# [예상 - 미검증] HTTP 200, 토큰 0, tcp 80 0, 두 노드 주소 사이 udp 51871. 근거: 책 p302~p303.
# 틀리면: peer-count, 캡처 인터페이스를 본다. native routing 이라 안쪽 VXLAN 은 원래 없다
# [예상 - 미검증] last-handshake-time 이 최근이고 transfer-tx, transfer-rx 가 는다. 근거: 문서, API 모델 WireguardPeer.
# 값이 그대로여도 이것만으로 판정하지 않는다

step "3단계: hostNetwork 반례"
owned_apply -f "$W14/manifests/client-host.yaml"
kubectl wait --for=condition=Ready pod/client-host --timeout=120s
cap_start hostnet
req client-host
cap_stop hostnet
# [예상 - 미검증] HTTP 200 이고 암호화를 켠 상태에서도 토큰이 평문으로 보인다. 근거: 책 p304, 문서 경로 표.
# 틀리면: nodeEncryption 이 켜졌는지 본다. 책은 출력을 싣지 않았다
echo "pcap: $out"
