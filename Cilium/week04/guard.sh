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
      "$LAB04_BASE_HOST"|"$LAB04_BASE_HOST"-ipam29|"$LAB04_BASE_HOST"-mpool) ;;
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
