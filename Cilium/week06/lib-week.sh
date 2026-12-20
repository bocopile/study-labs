# week06 앞글과 뒷글(part2) 실습이 source하는 공통 정의. 값은 호출한 스크립트가 덮어쓸 수 있다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/lib.sh"
source "$(dirname "${BASH_SOURCE[0]}")/guard.sh"
LAB_OWNER=cilium-w06
NS=w6

step() { printf '\n== %s\n' "$*"; }

require_lima() {
  [[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
}

agent() {
  lab_kube -n kube-system exec ds/cilium -c cilium-agent -- "$@"
}

# $1 네임스페이스, $2 study-lab 라벨 값(소유자 이름). 이미 있으면 중단한다. 생성 직후 UID를 상태 파일에 적는다.
create_lab_namespace() {
  local ns="$1" owner="$2" existing uid dir
  existing="$(lab_kube get ns "$ns" --ignore-not-found -o name)"
  [[ -z "$existing" ]] || die "$ns 네임스페이스가 이미 있다. 무엇인지 확인하고 정리한 뒤 다시 한다"
  lab_kube create namespace "$ns" --dry-run=client -o json |
    jq --arg label "$owner" --arg key "$LAB_OWNER_KEY" --arg owner "$LAB_OWNER" '
      .metadata.labels["study-lab"] = $label | .metadata.annotations[$key] = $owner
    ' | lab_kube create -f -
  uid="$(lab_kube get ns "$ns" -o jsonpath='{.metadata.uid}')" || return 1
  dir="$(lab_state_dir)" || return 1
  printf '%s\n' "$uid" >"$dir/ns-$ns.uid"
}

# $1 네임스페이스, $2 study-lab 라벨 값. 소유 라벨, 소유 표시, 생성 때 적어 둔 UID가 모두 맞을 때만 지운다.
delete_lab_namespace() {
  local ns="$1" owner="$2" live uid dir recorded
  live="$(lab_kube get ns "$ns" --ignore-not-found -o json)"
  if [[ -z "$live" ]]; then
    echo "$ns: 이미 없음"
    return 0
  fi
  if [[ "$(jq -r '.metadata.labels["study-lab"] // ""' <<<"$live")" != "$owner" ]]; then
    echo "건너뜀: $ns 의 study-lab 라벨이 $owner 가 아니다. 이 실습이 만든 네임스페이스가 아닐 수 있다" >&2
    return 1
  fi
  if ! owned_require namespace "$ns"; then
    echo "건너뜀: $ns 의 소유 표시($LAB_OWNER_KEY)가 $LAB_OWNER 가 아니다" >&2
    return 1
  fi
  uid="$(jq -r '.metadata.uid' <<<"$live")"
  dir="$(lab_state_dir)" || return 1
  recorded="$(cat "$dir/ns-$ns.uid" 2>/dev/null || true)"
  if [[ -z "$recorded" || "$recorded" != "$uid" ]]; then
    echo "건너뜀: $ns 의 UID($uid)가 생성 때 적어 둔 값('$recorded')과 다르거나 기록이 없다. 직접 만든 네임스페이스라면 직접 지운다" >&2
    return 1
  fi
  owned_delete namespace --field-selector "metadata.name=$ns" -l "study-lab=$owner" || return 1
  rm -f "$dir/ns-$ns.uid"
}

# $1 네임스페이스, $2 준비 완료 어노테이션 이름
require_ready_ns() {
  local ns="$1" key="$2" ready
  owned_require ns "$ns" || die "$ns 가 이 실습의 소유가 아니거나 없다. 앞 단계(E2 또는 06B-E1)를 먼저 끝낸다"
  ready="$(lab_kube get ns "$ns" -o json | jq -r --arg key "$key" '.metadata.annotations[$key] // ""')"
  [[ "$ready" == true ]] || die "$ns 준비가 끝나지 않았다. 정리한 뒤 앞 단계를 다시 실행한다"
}

# E2가 만든 w6를 요구한다.
require_setup() {
  require_ready_ns "$NS" study-labs.dev/w6-ready
  owned_require -n "$NS" deployment httpd || die "E2의 httpd Deployment가 필요하다"
  owned_require -n "$NS" pod netshoot-client || die "E2의 netshoot-client가 필요하다"
  lab_kube -n "$NS" wait --for=condition=Ready pod --all --timeout=0s
}

# w6의 httpd Service ClusterIP
cip() {
  lab_kube -n "$NS" get svc httpd -o jsonpath='{.spec.clusterIP}'
}

# /proc/net/tcp의 16진수 주소(예: D002000A)를 점 표기로 바꾼다(리틀엔디안이라 바이트를 뒤집는다).
hex_to_ip() {
  local h="$1"
  printf '%d.%d.%d.%d' "0x${h:6:2}" "0x${h:4:2}" "0x${h:2:2}" "0x${h:0:2}"
}

# $1 파일, $2 패턴, $3 대기 초. 패턴이 파일에 나타나면 0.
wait_line() {
  local i
  for ((i = 0; i < $3 * 2; i++)); do
    if grep -q -- "$2" "$1" 2>/dev/null; then return 0; fi
    sleep 0.5
  done
  return 1
}
