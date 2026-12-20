# 10주차 공용 가드. lib.sh가 common/kind/lib.sh 뒤에 source한다.
#
# 환경 B(kind 3노드)에 환경 D(클러스터 밖 컨테이너 w10-client, w10-frr, 인터넷에서 이미지와 차트 받기)를 더한 실습이다.
# common/kind/lib.sh의 require_context는 context 이름만 본다. 이 가드는 같은 검사를 생성 기록, 노드 이름, Cilium 차트 버전까지
# 넓힌다(공용 파일은 바꾸지 않았다). 컨테이너는 소유 라벨과 만들 때 적어 둔 전체 ID가 모두 맞을 때만 지운다.

W10_OWNER_LABEL=cilium-w10
W10_NODES="kind-control-plane kind-worker kind-worker2"

# 클러스터가 common/kind/up.sh week10 으로 만든 kind 3노드인지 본다(Helm을 읽지 못하는 상태의 정리에도 쓴다).
require_cluster() {
  local nodes want
  [[ "$CLUSTER_NAME" == kind ]] || die "CLUSTER_NAME 은 kind 이어야 한다(현재 $CLUSTER_NAME)"
  kind_owned "$(kind_state_dir)" "$CLUSTER_NAME" ||
    die "common/kind/up.sh week10 으로 만든 클러스터가 아니다(생성 기록과 현재 노드 ID 불일치)"
  nodes="$(lab_kube get node -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | sort | paste -sd' ' -)" ||
    die "노드 목록을 읽지 못했다"
  want="$(tr ' ' '\n' <<<"$W10_NODES" | sort | paste -sd' ' -)"
  [[ "$nodes" == "$want" ]] || die "노드가 $W10_NODES 가 아니다(현재 $nodes)"
}

# require_cluster에 Cilium 차트 버전 확인을 더한다.
require_env_b() {
  local version
  require_cluster
  version="$(lab_helm_state | jq -er .version)" ||
    die "cilium Helm 릴리스를 읽지 못했다. common/kind/up.sh 로 설치한 클러스터여야 한다"
  [[ "$version" == "$CILIUM_VERSION" ]] || die "Cilium 차트가 $CILIUM_VERSION 이 아니다(현재 $version)"
}

# L2 Announcements와 BGP 예제는 kube-proxy 대체(KPR)를 전제한다.
require_kpr() {
  local kpr
  kpr="$(lab_kube -n kube-system get configmap cilium-config -o jsonpath='{.data.kube-proxy-replacement}')" ||
    die "cilium-config 를 읽지 못했다"
  [[ "$kpr" == true ]] || die "kube-proxy-replacement 가 true 가 아니다(현재 '$kpr')"
}

# 컨테이너 소유 기록. 만든 직후 docker run 이 돌려준 전체 ID를 상태 파일에 적는다. $1 이름, $2 ID
record_container() {
  local dir
  dir="$(lab_state_dir)" || return
  printf '%s\n' "$2" >"$dir/container-$1.id"
}

# 소유 라벨과 기록된 전체 ID가 모두 맞으면 0
container_owned() {
  local name="$1" id label dir recorded
  id="$(docker inspect --type container -f '{{.Id}}' "$name" 2>/dev/null)" || return 1
  label="$(docker inspect --type container -f '{{index .Config.Labels "lab"}}' "$name")" || return 1
  dir="$(lab_state_dir)" || return 1
  recorded="$(cat "$dir/container-$name.id" 2>/dev/null || true)"
  [[ "$label" == "$W10_OWNER_LABEL" && -n "$recorded" && "$recorded" == "$id" ]]
}

# 이름이 없으면 0. 있고 소유가 맞으면 지운다. 소유가 맞지 않으면 건너뛰고 1.
rm_container() {
  local name="$1" id dir
  docker inspect --type container "$name" >/dev/null 2>&1 || return 0
  if ! container_owned "$name"; then
    echo "건너뜀: 컨테이너 $name 의 소유 라벨 또는 생성 때 적어 둔 ID 가 맞지 않는다. 이 실습이 만든 것이 아닐 수 있다. 직접 확인한 뒤 지운다" >&2
    return 1
  fi
  id="$(docker inspect --type container -f '{{.Id}}' "$name")" || return 1
  docker rm -f "$id" >/dev/null || return 1
  echo "삭제: 컨테이너 $name"
  dir="$(lab_state_dir)" && rm -f "$dir/container-$name.id"
  return 0
}

# FRR 컨테이너가 이 실습의 것이고 실행 중인지 본다
require_frr() {
  container_owned w10-frr || die "w10-frr 가 없거나 이 실습의 컨테이너가 아니다. e7 을 먼저 한다"
  [[ "$(docker inspect -f '{{.State.Running}}' w10-frr)" == true ]] || die "w10-frr 가 실행 중이 아니다. cleanup.sh 후 e7 을 다시 한다"
}

# BGP 풀은 kind 서브넷 밖이어야 한다(안에 있으면 L2 와 같은 대역이라 의미가 달라진다). kind 서브넷이 /16 이 아니면 e2 가 이미 막는다.
bgp_pool_outside_kind() {
  local subnet
  subnet="$(docker network inspect kind -f '{{range .IPAM.Config}}{{println .Subnet}}{{end}}' | grep -v : | grep . | head -1)"
  [[ "$subnet" == */16 ]] || return 0
  [[ "$(cut -d. -f1-2 <<<"$subnet")" != "$(cut -d. -f1-2 <<<"$BGP_POOL_CIDR")" ]]
}
