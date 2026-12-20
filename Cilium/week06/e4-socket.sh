#!/usr/bin/env bash
# LAB-06-E4~E7 (읽기 전용, 연결 하나): 같은 연결 하나에서 소켓 원격 주소(O1), getpeername(O5), 역변환 항목과 cgroup 프로그램(O3),
# 첫 SYN의 목적지(O2), trace-sock 이벤트(O4)를 읽는다. 본문의 터미널 A, B, C, D를 한 스크립트가 백그라운드로 나눠 돌린다.
# 선행: E2. 연결은 본문과 같이 30초 연다. 캡처(A)와 monitor(D)는 같은 시간 안에 끝나도록 LAB06_CAPTURE_SECONDS(기본 40)로 제한한다.
# 도구가 없으면 해당 섹션만 건너뛴다: python3(netshoot 안, 없으면 nc로 O1만), tcpdump(E6), bpftool(O3), agent 안의 timeout(E7).
# 이 스크립트는 클러스터 객체를 만들거나 바꾸지 않는다. E9가 KPR을 끈 뒤 같은 관찰을 하려고 LAB06_EXPECT_KPR=false로 다시 부른다.
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"
require_env_a
require_setup
SECS="${LAB06_CAPTURE_SECONDS:-40}"
[[ "$SECS" =~ ^[0-9]+$ ]] && (( SECS >= 35 && SECS <= 120 )) || die "LAB06_CAPTURE_SECONDS는 35~120의 정수로 준다"

TMP="$(mktemp -d)"
PIDS=()
cleanup_bg() {
  local p
  for p in "${PIDS[@]:-}"; do
    [[ -z "$p" ]] || kill "$p" 2>/dev/null || true
  done
  rm -rf "$TMP"
}
trap cleanup_bg EXIT
trap 'exit 130' INT TERM

step "준비: 도구와 값"
sudo -n true 2>/dev/null || die "sudo를 암호 없이 쓸 수 있어야 한다(tcpdump, bpftool)"
CIP="$(cip)"
HAVE_PY=no
lab_kube -n "$NS" exec netshoot-client -- sh -c 'command -v python3' >/dev/null 2>&1 && HAVE_PY=yes
HAVE_TCPDUMP=no
command -v tcpdump >/dev/null 2>&1 && HAVE_TCPDUMP=yes
HAVE_BPFTOOL=no
command -v bpftool >/dev/null 2>&1 && HAVE_BPFTOOL=yes
HAVE_AGENT_TIMEOUT=no
agent sh -c 'command -v timeout' >/dev/null 2>&1 && HAVE_AGENT_TIMEOUT=yes
echo "ClusterIP=$CIP  python3(netshoot)=$HAVE_PY  tcpdump=$HAVE_TCPDUMP  bpftool=$HAVE_BPFTOOL  timeout(agent)=$HAVE_AGENT_TIMEOUT"
echo "KPR 설정: kube-proxy-replacement=$(lab_kube -n kube-system get configmap cilium-config -o jsonpath='{.data.kube-proxy-replacement}')"

step "터미널 A(E6): SYN만 캡처를 시작한다(ACK가 꺼진 포트 80 패킷)"
APID=""
if [[ "$HAVE_TCPDUMP" == yes ]]; then
  sudo -n timeout "$SECS" tcpdump -nni any -l 'tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn and port 80' >"$TMP/A" 2>&1 &
  APID=$!
  PIDS+=("$APID")
  wait_line "$TMP/A" 'listening on' 10 || echo "경고: tcpdump 시작 줄을 확인하지 못했다(그래도 진행한다)"
else
  echo "tcpdump가 없어 E6은 건너뛴다"
fi

step "터미널 D(E7, 선택): trace-sock 이벤트를 받기 시작한다"
DPID=""
if [[ "$HAVE_AGENT_TIMEOUT" == yes ]]; then
  agent timeout "$SECS" cilium-dbg monitor -v -t trace-sock >"$TMP/D" 2>&1 &
  DPID=$!
  PIDS+=("$DPID")
  wait_line "$TMP/D" 'Listening' 8 || echo "(monitor 시작 줄을 확인하지 못했다. 진행한다)"
else
  echo "agent 컨테이너에 timeout이 없어 E7은 건너뛴다(종료되지 않는 exec를 남기지 않기 위해)"
fi

step "터미널 B(E4): 연결을 30초 열고 getpeername, 로컬 주소와 포트, 소켓 쿠키(SO_COOKIE 57)를 출력한다"
BPID=""
if [[ "$HAVE_PY" == yes ]]; then
  lab_kube -n "$NS" exec netshoot-client -- python3 -c "
import socket, struct, sys, time
s = socket.create_connection(('$CIP', 80))
ck = struct.unpack('Q', s.getsockopt(socket.SOL_SOCKET, 57, 8))[0]
print('getpeername', s.getpeername(), 'local', s.getsockname(), 'local_port_hex', format(s.getsockname()[1], '04X'), 'cookie', ck)
sys.stdout.flush()
time.sleep(30)
" >"$TMP/B" 2>&1 </dev/null &
  BPID=$!
  PIDS+=("$BPID")
  wait_line "$TMP/B" getpeername 20 || { cat "$TMP/B"; die "연결 줄이 나오지 않았다. 위 출력을 읽는다"; }
else
  echo "python3가 없다. nc로 연결만 열고 O1만 읽는다(O5와 쿠키는 생략)"
  lab_kube -n "$NS" exec netshoot-client -- sh -c "sleep 30 | nc $CIP 80 > /dev/null" >"$TMP/B" 2>&1 </dev/null &
  BPID=$!
  PIDS+=("$BPID")
  sleep 3
fi
cat "$TMP/B"

LPORT_HEX=""; LPORT=""; COOKIE=""; LIP=""; PEER_IP=""
if [[ "$HAVE_PY" == yes ]]; then
  LPORT_HEX="$(sed -n 's/.*local_port_hex \([0-9A-F]*\) .*/\1/p' "$TMP/B")"
  COOKIE="$(sed -n 's/.*cookie \([0-9]*\).*/\1/p' "$TMP/B")"
  LIP="$(sed -n "s/.*local ('\([0-9.]*\)'.*/\1/p" "$TMP/B")"
  PEER_IP="$(sed -n "s/^getpeername ('\([0-9.]*\)'.*/\1/p" "$TMP/B")"
  [[ -n "$LPORT_HEX" && -n "$COOKIE" && -n "$LIP" && -n "$PEER_IP" ]] || die "터미널 B의 첫 줄에서 값을 읽지 못했다. 위 출력을 확인한다"
  LPORT=$((16#$LPORT_HEX))
fi

step "터미널 C(E4): 소켓 줄(O1)과 Pod IP(본문 명령 그대로, 15초 안에 끝낸다)"
PROC="$(lab_kube -n "$NS" exec netshoot-client -- sh -c "awk 'NR==1 || \$3 ~ /:0050\$/' /proc/net/tcp")"
printf '%s\n' "$PROC"
lab_kube -n "$NS" get pods -l app=httpd -o wide
PODIPS="$(lab_kube -n "$NS" get pods -l app=httpd -o json | jq -r '.items[] | select(.metadata.deletionTimestamp == null) | .status.podIP // empty')"

step "E4 판정 근거: O1(rem_address)과 O5(getpeername)"
if [[ "$HAVE_PY" == yes ]]; then
  REM_HEX=""; ST=""
  read -r REM_HEX ST <<<"$(awk -v p="$LPORT_HEX" 'NR > 1 && toupper($2) ~ (":" p "$") {print $3, $4; exit}' <<<"$PROC")" || true
  if [[ -z "$REM_HEX" ]]; then
    echo "판정 보류: /proc/net/tcp에서 출발 포트 $LPORT_HEX 줄을 찾지 못했다(연결이 이미 닫혔거나 다른 네임스페이스를 읽었다)"
  else
    REM_IP="$(hex_to_ip "${REM_HEX%%:*}")"
    echo "OBSERVED: 출발 $LIP:$LPORT, rem_address=$REM_HEX -> $REM_IP, st=$ST, getpeername IP=$PEER_IP, ClusterIP=$CIP"
    echo "OBSERVED: httpd Pod IP = $(tr '\n' ' ' <<<"$PODIPS")"
    echo "EXPECTED(소스 조건에서 읽은 예측, 실행 결과 아님): 소켓 시점 변환이면 O1은 백엔드 Pod IP, O5는 ClusterIP"
    if [[ "$REM_IP" == "$CIP" ]]; then
      echo "판정: O1이 ClusterIP다. 이 구성에서 이 연결은 소켓 시점에 바뀌지 않았다. 원인은 E1의 Coverage와 ConfigMap으로 따로 가린다"
    elif grep -qxF "$REM_IP" <<<"$PODIPS"; then
      if [[ "$PEER_IP" == "$CIP" ]]; then
        echo "판정: O1은 백엔드 Pod IP이고 O5는 ClusterIP다. 둘이 갈리므로 소켓 시점 변환 쪽의 증거다"
      else
        echo "판정: O1은 백엔드 Pod IP인데 O5도 ClusterIP가 아니다($PEER_IP). 역변환이 적용되지 않은 경우(getpeername4 미부착, 항목이 밀려남 등)가 한 후보다. 원인은 따로 가린다"
      fi
    else
      echo "판정 보류: rem_address가 ClusterIP도 httpd Pod IP도 아니다. 시점이 어긋났거나 다른 연결일 수 있다"
    fi
  fi
else
  echo "python3가 없어 O5와 출발 포트 확인을 건너뛴다. O1은 위 /proc/net/tcp 출력의 rem_address를 직접 뒤집어 읽는다(예: D002000A -> 10.0.2.208)"
  echo "출발 포트는 다음 명령으로 읽는다: kubectl -n w6 exec netshoot-client -- ss -tn '( dport = :80 )'"
fi

step "터미널 C(E5): 역변환 항목(socknat)과 cgroup 프로그램(O3)"
SOCKNAT="$(agent cilium-dbg bpf socknat list)"
sed -n '1,40p' <<<"$SOCKNAT"
if [[ -n "$COOKIE" ]]; then
  grep -F -- "$COOKIE" <<<"$SOCKNAT" ||
    echo "(소켓 쿠키 $COOKIE 가 든 줄 없음. 출력의 쿠키 표기 형식은 확인하지 못했으므로 줄이 없다는 것만으로 원인을 가르지 않는다)"
fi
if [[ "$HAVE_BPFTOOL" == yes ]]; then
  sudo -n bpftool cgroup tree | grep cil_sock ||
    echo "(cil_sock 출력 없음. KPR이 꺼졌거나 경로가 다르다. mount | grep cgroup2 로 경로를 찾아 sudo bpftool cgroup tree <경로> | grep cil_sock 으로 다시 본다)"
else
  echo "bpftool이 없어 O3은 읽지 못한다"
fi

step "연결이 끝나고 캡처가 멈출 때까지 기다린다(약 ${SECS}초)"
wait "$BPID" || echo "(터미널 B의 종료 코드가 0이 아니다)"
[[ -z "$APID" ]] || wait "$APID" || true
[[ -z "$DPID" ]] || wait "$DPID" || true

step "터미널 A(E6): SYN 캡처 중 터미널 B의 출발 주소와 포트를 가진 줄"
if [[ -z "$APID" ]]; then
  echo "(건너뜀)"
elif [[ -n "$LIP" ]]; then
  grep -F -- "$LIP.$LPORT >" "$TMP/A" || echo "(같은 출발 주소와 포트의 SYN 줄 없음)"
  echo "--- 캡처 전체(앞 30줄). 출발 포트만으로 줄을 고르지 않는다"
  sed -n '1,30p' "$TMP/A"
else
  sed -n '1,30p' "$TMP/A"
fi
echo "EXPECTED(예측, 실행 결과 아님): 소켓 시점 변환이면 클라이언트 쪽 lxc에서도 SYN 목적지가 백엔드 IP. 패킷 경로 변환이면 캡처 위치가 tc 프로그램의 앞뒤 어디인지에 따라 달라진다(순서는 확인하지 못했다)"

step "터미널 D(E7, 선택): trace-sock 이벤트"
if [[ -z "$DPID" ]]; then
  echo "(건너뜀)"
elif [[ -s "$TMP/D" ]]; then
  sed -n '1,40p' "$TMP/D"
else
  echo "(출력 없음: 본문대로 변환이 없었다는 뜻이 아니다. 집계 수준과 속도 제한 때문일 수 있어 이것만으로 tc 경로를 단정하지 않는다)"
fi
