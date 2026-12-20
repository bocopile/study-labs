#!/usr/bin/env bash
# LAB-14-E4 (쓰기, 환경 B: Pod 3개, 암호화 켜기, 캡처 컨테이너): 암호화 전, 후, hostNetwork 의 노드 사이 캡처
# 선행: common/kind/up.sh week14, 암호화가 꺼진 상태(e2 를 했다면 cleanup.sh 먼저). 끝나면 cleanup.sh
# 공유 로그 마스킹: 이 스크립트의 stdout 은 증적 로그에 그대로 저장된다. 그래서 토큰이 든 줄과 hex 덤프는 stdout 에 내지 않고
# pcap 폴더 안 파일에 쓰며, peer 값은 공개키 앞 6자와 개수, 핸드셰이크, 바이트 값만 낸다. pcap 과 그 폴더의 파일은 공유하거나
# 저장소에 넣지 않는다(증적 폴더는 저장소 밖이며 evidence_dir 가 확인한다).
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b

step "시작 상태"
kubectl get nodes
require_wg_off
require_no_lab_pods web client client-host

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
chmod 700 "$out"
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
  # 토큰 줄과 hex 덤프는 로그에 남기지 않고 파일로 보낸다(공유 금지). 열어 볼 때는 less 로 직접 본다
  read_cap "$1" -lAn | grep Bearer >"$out/$1-bearer.txt" || true
  read_cap "$1" -vXXn -c 3 'udp port 51871' >"$out/$1-hex.txt" || true
  echo "[$1] 토큰 줄과 udp 51871 hex 덤프(처음 3개)는 $out/$1-*.txt 에 저장했다. 공유하지 않는다"
}
# 시험 토큰이다. 책의 예시 값을 쓰며 실제 토큰을 넣지 않는다
req() { kubectl exec "$1" -- curl -s -m 10 -o /dev/null -w "$1 %{http_code}\n" -H "Authorization: Bearer MYSECRETTOKEN" "http://$web_ip" || echo "$1 exit=$?"; }
# peer 값은 요약만 낸다(공개키 앞 6자, allowed-ips 개수, last-handshake-time, transfer-tx/rx). 원본 debuginfo 는 출력하지 않는다
peers() {
  kubectl -n kube-system exec "$(agent_on "$NODE2")" -c cilium-agent -- cilium-dbg debuginfo --output json |
    jq -c "[.encryption.wireguard.interfaces[]?.peers[]?] | $WG_PEER_JQ"
}

step "1단계: 끈 상태 (양성 대조군)"
cap_start before
req client
cap_stop before

step "암호화 켜기"
set_wireguard true
kubectl get ciliumnode "$NODE1" -o json |
  jq -r '"NODE1 공개키(앞 6자): " + ((.metadata.annotations["network.cilium.io/wg-pub-key"] // "(없음)")[0:6] + "…")'

step "2단계: 켠 뒤. 요청 전 peer 값(요약)"
peers
cap_start after
req client
cap_stop after
step "요청 뒤 peer 값(요약)"
peers

step "3단계: hostNetwork 반례"
owned_apply -f "$W14/manifests/client-host.yaml"
kubectl wait --for=condition=Ready pod/client-host --timeout=120s
cap_start hostnet
req client-host
cap_stop hostnet
echo "pcap 폴더: $out (공유 금지, 저장소에 넣지 않는다. 필요 없으면 직접 지운다)"
