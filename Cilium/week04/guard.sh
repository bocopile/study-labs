# week04 E2~E4 공용 가드와 CIDR 계산 함수. common/lib.sh를 먼저 source한다.
#
# E2~E4의 설치 스크립트는 Cilium 설치 값(풀 크기, IPAM 모드)을 정하므로 일회용 VM에서만 쓴다.
# common/lib.sh의 require_context는 호스트 이름을 lima-cilium-lab으로 고정하므로, 같은 검사를
# 격리 VM 이름으로 반복한다(공용 파일은 바꾸지 않았다).

LAB04_BASE_HOST=lima-cilium-lab

_lab04_check_node() {
  local host="$1"
  [[ -z "${KUBECONFIG:-}" || "$KUBECONFIG" == "$LAB_KUBECONFIG" ]] ||
    die "KUBECONFIG는 $LAB_KUBECONFIG 이어야 한다"
  [[ -r "$LAB_KUBECONFIG" ]] || die "k3s kubeconfig를 읽을 수 없다"
  export KUBECONFIG="$LAB_KUBECONFIG"
  [[ "$(kubectl config current-context)" == "$LAB_KUBE_CONTEXT" ]] || die "예상 context는 default다"
  [[ "$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')" == https://127.0.0.1:6443 ]] ||
    die "k3s API가 로컬 주소에 있지 않다"
  lab_kube get nodes -o json | jq -e --arg node "$host" --arg version "$LAB_K3S_VERSION" '
    (.items | length) == 1 and (.items[0] |
      .metadata.name == $node and .metadata.labels["node-role.kubernetes.io/control-plane"] != null
      and .status.nodeInfo.architecture == "arm64" and .status.nodeInfo.kubeletVersion == $version)
  ' >/dev/null || die "예상 대상은 이 VM의 arm64 k3s 서버 노드 1대($LAB_K3S_VERSION)다"
}

# $1 격리 VM 접미사(ipam29, mpool, any). $2 deny(기본) | allow-control(기본 cilium-lab에서 대조군 실행 허용)
# any는 정리 스크립트용이며 기본 VM과 두 격리 VM을 모두 받는다.
require_isolated_context() {
  local suffix="$1" mode="${2:-deny}" host
  host="$(hostname -s)"
  if [[ "$suffix" == any ]]; then
    case "$host" in
      "$LAB04_BASE_HOST"|"$LAB04_BASE_HOST"-ipam29|"$LAB04_BASE_HOST"-mpool|"$LAB04_BASE_HOST"-fault) ;;
      *) die "이 VM에서는 실행하지 않는다: $host" ;;
    esac
  elif [[ "$host" == "$LAB04_BASE_HOST" ]]; then
    [[ "$mode" == allow-control ]] ||
      die "기본 cilium-lab에서는 실행하지 않는다. 이 실습은 Cilium 설치 값을 바꾼다. 일회용 VM $LAB04_BASE_HOST-$suffix 에서 실행한다(week04/README.md 1절)"
    [[ "${LAB04_BASE_VM_CONTROL:-}" == yes ]] ||
      die "기본 cilium-lab은 대조군으로만 쓴다. 설치 값을 바꾸지 않는 이 스크립트를 의도해서 실행하려면 LAB04_BASE_VM_CONTROL=yes 를 준다"
    echo "주의: 기본 cilium-lab에서 대조군으로 실행한다. 설치 값은 바꾸지 않는다" >&2
  else
    [[ "$host" == "$LAB04_BASE_HOST-$suffix" ]] || die "예상 VM은 $LAB04_BASE_HOST-$suffix 이다(현재 $host)"
  fi
  _lab04_check_node "$host"
}

# cluster-pool을 쓰는 노드 하나짜리 VM용 검사(LAB 03, 06, 07, 10). 격리 VM은 cilium-lab-fault(기본 설치 값 그대로 새로 만든
# VM)와 cilium-lab-ipam29다. 기본 cilium-lab은 allow-control이고 LAB04_BASE_VM_CONTROL=yes를 줄 때만 받는다.
require_cluster_pool_vm() {
  local mode="${1:-deny}" host
  host="$(hostname -s)"
  case "$host" in
    "$LAB04_BASE_HOST"-fault|"$LAB04_BASE_HOST"-ipam29) ;;
    "$LAB04_BASE_HOST")
      [[ "$mode" == allow-control ]] ||
        die "기본 cilium-lab에서는 실행하지 않는다. 일회용 VM $LAB04_BASE_HOST-fault 를 만들어 쓴다(week04/README.md)"
      [[ "${LAB04_BASE_VM_CONTROL:-}" == yes ]] ||
        die "기본 cilium-lab은 대조군으로만 쓴다. 의도해서 실행하려면 LAB04_BASE_VM_CONTROL=yes 를 준다"
      echo "주의: 기본 cilium-lab에서 대조군으로 실행한다. 설정은 바꾸지 않는다" >&2 ;;
    *) die "예상 VM은 $LAB04_BASE_HOST-fault 또는 $LAB04_BASE_HOST-ipam29 이다(현재 $host)" ;;
  esac
  _lab04_check_node "$host"
}

# 노드가 둘 이상일 수 있는 격리 VM의 서버 노드용 검사(LAB 04, 09). 노드 수와 이름은 보지 않고, 읽기만 하는 스크립트에서 쓴다.
require_isolated_server() {
  local host
  host="$(hostname -s)"
  case "$host" in
    "$LAB04_BASE_HOST"-fault|"$LAB04_BASE_HOST"-ipam29|"$LAB04_BASE_HOST"-mpool) ;;
    *) die "격리 VM의 서버 노드에서 실행한다(현재 $host)" ;;
  esac
  [[ -z "${KUBECONFIG:-}" || "$KUBECONFIG" == "$LAB_KUBECONFIG" ]] || die "KUBECONFIG는 $LAB_KUBECONFIG 이어야 한다"
  [[ -r "$LAB_KUBECONFIG" ]] || die "k3s kubeconfig를 읽을 수 없다"
  export KUBECONFIG="$LAB_KUBECONFIG"
  [[ "$(kubectl config current-context)" == "$LAB_KUBE_CONTEXT" ]] || die "예상 context는 default다"
}

# CIDR 계산(IPv4). 64비트 정수 산술을 쓴다.
ip2int() {
  local IFS=. a b c d
  read -r a b c d <<<"$1"
  echo $(( (a << 24) + (b << 16) + (c << 8) + d ))
}

# "a.b.c.d/n" -> "첫주소 끝주소"(정수). 호스트 비트가 있으면 네트워크 주소로 내린다.
cidr_range() {
  local ip="${1%/*}" n="${1#*/}" start size
  start="$(ip2int "$ip")"
  size=$(( 1 << (32 - n) ))
  start=$(( start & ~(size - 1) & 0xFFFFFFFF ))
  echo "$start $(( start + size - 1 ))"
}

cidr_overlaps() {
  local a1 a2 b1 b2
  read -r a1 a2 <<<"$(cidr_range "$1")"
  read -r b1 b2 <<<"$(cidr_range "$2")"
  (( a1 <= b2 && b1 <= a2 ))
}

ip_in_cidr() {
  local ip c1 c2
  ip="$(ip2int "$1")"
  read -r c1 c2 <<<"$(cidr_range "$2")"
  (( ip >= c1 && ip <= c2 ))
}

# 후보 CIDR이 이 VM의 주소와 경로에 겹치는지 본다. 겹치면 중단한다.
assert_cidrs_free() {
  local nets net cand
  nets="$({ ip -4 -o addr show | awk '{print $4}'; ip -4 route show | awk '$1 ~ /^[0-9]/ {print $1}'; } | sort -u)"
  for cand in "$@"; do
    while IFS= read -r net; do
      [[ -n "$net" ]] || continue
      [[ "$net" == */* ]] || net="$net/32"
      if cidr_overlaps "$cand" "$net"; then
        die "후보 $cand 가 이 VM의 주소나 경로 $net 와 겹친다. 다른 대역을 고른다"
      fi
    done <<<"$nets"
  done
}

# 에이전트의 IPv4 IPAM 줄을 "n m CIDR"로 낸다(cluster-pool, kubernetes 모드의 'IPv4: n/m allocated from ...').
agent_ipam() {
  local line
  line="$(lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep -E 'IPv4: [0-9]+/[0-9]+ allocated from' | head -n 1)" || return 1
  [[ "$line" =~ IPv4:\ ([0-9]+)/([0-9]+)\ allocated\ from\ ([0-9./]+) ]] || return 1
  echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]} ${BASH_REMATCH[3]}"
}

# CIDR 문자열 검사. cidr_range는 입력을 산술 확장에 그대로 쓰므로 인자와 설정 맵 값은 먼저 이 함수로 거른다.
valid_cidr() {
  local o
  [[ "$1" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})/([0-9]{1,2})$ ]] || return 1
  for o in 1 2 3 4; do (( 10#${BASH_REMATCH[o]} <= 255 )) || return 1; done
  (( 10#${BASH_REMATCH[5]} <= 32 ))
}

# 읽기 전용 스크립트(E10, E11)와 cleanup용 서버 노드 검사. 노드 수는 보지 않는다(LAB 04 뒤 Worker가 붙은 VM에서도 쓰기 위해).
# 호스트 이름이 기본 VM 또는 격리 VM 4종이고, 같은 이름의 컨트롤 플레인 노드가 있어야 한다.
require_lab_server() {
  local host
  host="$(hostname -s)"
  case "$host" in
    "$LAB04_BASE_HOST"|"$LAB04_BASE_HOST"-ipam29|"$LAB04_BASE_HOST"-mpool|"$LAB04_BASE_HOST"-fault) ;;
    *) die "이 VM에서는 실행하지 않는다: $host" ;;
  esac
  [[ -z "${KUBECONFIG:-}" || "$KUBECONFIG" == "$LAB_KUBECONFIG" ]] || die "KUBECONFIG는 $LAB_KUBECONFIG 이어야 한다"
  [[ -r "$LAB_KUBECONFIG" ]] || die "k3s kubeconfig를 읽을 수 없다"
  export KUBECONFIG="$LAB_KUBECONFIG"
  [[ "$(kubectl config current-context)" == "$LAB_KUBE_CONTEXT" ]] || die "예상 context는 default다"
  [[ "$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')" == https://127.0.0.1:6443 ]] ||
    die "k3s API가 로컬 주소에 있지 않다"
  lab_kube get nodes -o json | jq -e --arg node "$host" '
    any(.items[]; .metadata.name == $node and .metadata.labels["node-role.kubernetes.io/control-plane"] != null)
  ' >/dev/null || die "이 VM의 서버 노드($host)를 찾지 못했다"
}

# IPv4 IPAM 줄을 "n m CIDR"로 낸다. 읽지 못하거나 n, m이 숫자가 아니거나 m이 0이면 실패(return 1)한다.
# 호출 쪽은 반드시 line="$(ipam_line)" || die "..." 로 받는다. read <<<"$(...)" || die 는 실패를 삼키므로 쓰지 않는다.
ipam_line() {
  local line n m c
  line="$(agent_ipam)" || return 1
  read -r n m c <<<"$line"
  [[ "$n" =~ ^[0-9]+$ && "$m" =~ ^[1-9][0-9]*$ ]] || return 1
  echo "$n $m $c"
}
# n만 필요할 때(반복 확인용). 읽지 못하면 실패한다.
ipam_n() {
  local line
  line="$(ipam_line)" || return 1
  echo "${line%% *}"
}

# owned_delete는 resourceVersion 선행 조건을 쓰므로 조회와 삭제 사이에 객체가 갱신되면(막 만든 파드, 스케일 중인 Deployment) 409로 실패할 수 있다.
# 그럴 때를 위해 처음부터 다시 조회해 최대 3번 시도한다. 소유 표시 확인은 owned_delete가 매번 다시 한다.
w04_delete() {
  local i
  for i in 1 2 3; do
    owned_delete "$@" && return 0
    sleep 2
  done
  return 1
}

# ---- 변경 실험(E8, E9)의 복구 공용 ----
# 변경 전 상태는 lab_state_dir 아래 파일에 UID와 함께 저장하고, 복구는 UID가 같을 때만 한다.
# 스크립트가 죽어도 'bash week04/e8-operator-down.sh --restore'(E9도 같다)나 cleanup.sh가 이 기록으로 되돌린다.
W04_OP_DEP=cilium-operator
W04_DS=cilium
W04_KEY=w04-pause
W04_OP_STATE=w04-e8-operator.json
W04_AGENT_STATE=w04-e9-agent.json

w04_state_file() {
  local d
  d="$(lab_state_dir)" || return 1
  echo "$d/$1"
}

# 상태 파일을 임시 파일에 쓴 뒤 옮긴다(중간에 끊겨도 반쪽 파일이 남지 않는다).
w04_save_state() {
  local f="$1" tmp
  tmp="$(umask 077; mktemp "$f.XXXXXX")" || return 1
  if printf '%s\n' "$2" >"$tmp" && mv -f "$tmp" "$f"; then return 0; fi
  rm -f "$tmp"
  return 1
}

# EXIT 트랩 안에서 호출한다. record는 출력을 tee 파이프로 보내는데 Ctrl-C나 세션 끊김에서는 tee가 먼저 죽어
# 복구 중 echo가 SIGPIPE를 받으면 복구가 중단된다. 그래서 트랩 안에서는 신호를 무시하고 출력을 파일로 돌린 뒤
# (파일 경로 W04_RLOG), 끝나면 원래 stdout(파일 기술자 3)으로 복사를 시도하되 실패해도 무시한다.
# 스크립트 시작에서 'exec 3>&1'과 W04_RLOG 설정이 먼저 필요하다.
w04_quiet_begin() {
  trap '' PIPE INT HUP TERM
  set +e
  exec >>"$W04_RLOG" 2>&1 || true
}
w04_quiet_end() {
  cat "$W04_RLOG" >&3 2>/dev/null || true
}

# E8 복구: 기록한 복제본 수로 되돌리고, 다시 읽어 확인한다. 성공하면 상태 파일을 지운다. 실패하면 return 1.
w04_restore_operator() {
  local f st uid orig live cur
  f="$(w04_state_file "$W04_OP_STATE")" || { echo "복구 실패: 상태 디렉터리를 쓸 수 없다" >&2; return 1; }
  [[ -e "$f" ]] || { echo "복구할 오퍼레이터 기록이 없다($f)"; return 0; }
  st="$(cat "$f")" || return 1
  uid="$(jq -er '.uid' <<<"$st")" && orig="$(jq -er '.replicas' <<<"$st")" || { echo "복구 실패: 기록을 읽지 못했다($f)" >&2; return 1; }
  [[ "$orig" =~ ^[1-9][0-9]*$ ]] || { echo "복구 실패: 기록의 복제본 수가 이상하다($orig). $f 를 확인한다" >&2; return 1; }
  live="$(lab_kube -n kube-system get deployment "$W04_OP_DEP" -o jsonpath='{.metadata.uid}')" ||
    { echo "복구 실패: deployment $W04_OP_DEP 를 읽지 못했다. 직접: kubectl -n kube-system scale deployment $W04_OP_DEP --replicas=$orig" >&2; return 1; }
  [[ "$live" == "$uid" ]] ||
    { echo "복구 중단: 기록 UID($uid)와 현재 UID($live)가 다르다. 다른 객체일 수 있어 건드리지 않는다. $f 를 확인한다" >&2; return 1; }
  echo "복구: $W04_OP_DEP 복제본을 $orig 로 되돌린다"
  lab_kube -n kube-system scale deployment "$W04_OP_DEP" --replicas="$orig" ||
    { echo "복구 실패: scale 명령이 실패했다. 직접: kubectl -n kube-system scale deployment $W04_OP_DEP --replicas=$orig" >&2; return 1; }
  lab_kube -n kube-system rollout status deployment/"$W04_OP_DEP" --timeout=180s ||
    { echo "복구 확인 실패: rollout이 끝나지 않았다. 직접 확인한다" >&2; return 1; }
  cur="$(lab_kube -n kube-system get deployment "$W04_OP_DEP" -o jsonpath='{.spec.replicas}')" || return 1
  [[ "$cur" == "$orig" ]] || { echo "복구 실패: 복제본이 $cur 이다(기록 $orig)" >&2; return 1; }
  rm -f "$f"
  echo "복구 확인: $W04_OP_DEP 복제본 $cur, 상태 파일 삭제"
}

# E9 복구: nodeSelector의 w04-pause 키를 빼고, 선택자가 기록과 같은지와 에이전트 파드가 Ready인지 확인한다.
w04_restore_agent() {
  local f st uid want live_json live_uid now
  f="$(w04_state_file "$W04_AGENT_STATE")" || { echo "복구 실패: 상태 디렉터리를 쓸 수 없다" >&2; return 1; }
  [[ -e "$f" ]] || { echo "복구할 에이전트 기록이 없다($f)"; return 0; }
  st="$(cat "$f")" || return 1
  uid="$(jq -er '.uid' <<<"$st")" && want="$(jq -cS '.nodeSelector' <<<"$st")" || { echo "복구 실패: 기록을 읽지 못했다($f)" >&2; return 1; }
  [[ "$want" == \{*\} && "$want" != '{}' ]] || { echo "복구 실패: 기록의 nodeSelector가 이상하다($want)" >&2; return 1; }
  live_json="$(lab_kube -n kube-system get ds "$W04_DS" -o json)" ||
    { echo "복구 실패: DaemonSet $W04_DS 를 읽지 못했다" >&2; return 1; }
  live_uid="$(jq -r '.metadata.uid' <<<"$live_json")"
  [[ "$live_uid" == "$uid" ]] ||
    { echo "복구 중단: 기록 UID($uid)와 현재 UID($live_uid)가 다르다. 다른 객체일 수 있어 건드리지 않는다. $f 를 확인한다" >&2; return 1; }
  if jq -e --arg k "$W04_KEY" '(.spec.template.spec.nodeSelector // {}) | has($k)' <<<"$live_json" >/dev/null; then
    echo "복구: nodeSelector의 $W04_KEY 를 뺀다"
    lab_kube -n kube-system patch ds "$W04_DS" --type=json -p "[{\"op\":\"remove\",\"path\":\"/spec/template/spec/nodeSelector/$W04_KEY\"}]" ||
      { echo "복구 실패: patch가 실패했다. 직접: kubectl -n kube-system patch ds $W04_DS --type=json -p '[{\"op\":\"remove\",\"path\":\"/spec/template/spec/nodeSelector/$W04_KEY\"}]'" >&2; return 1; }
  else
    echo "nodeSelector에 $W04_KEY 가 이미 없다. 확인만 한다"
  fi
  now="$(lab_kube -n kube-system get ds "$W04_DS" -o json | jq -cS '.spec.template.spec.nodeSelector // {}')" || return 1
  [[ "$now" == "$want" ]] || { echo "복구 실패: nodeSelector가 기록과 다르다(현재 $now, 기록 $want)" >&2; return 1; }
  lab_kube -n kube-system rollout status ds/"$W04_DS" --timeout=300s ||
    { echo "복구 확인 실패: rollout이 끝나지 않았다. 직접 확인한다" >&2; return 1; }
  lab_kube -n kube-system wait --for=condition=Ready pod -l k8s-app=cilium --timeout=300s ||
    { echo "복구 확인 실패: 에이전트 파드가 Ready가 아니다" >&2; return 1; }
  rm -f "$f"
  echo "복구 확인: nodeSelector $now, 에이전트 파드 Ready, 상태 파일 삭제"
}
