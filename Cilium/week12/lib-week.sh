# 12주차 단일 노드 실습(환경 A, cilium-lab)과 2편에서 source 한다. kind 확장(week12/extra)은 extra/lib-week.sh를 쓴다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/lib.sh"
source "$(dirname "${BASH_SOURCE[0]}")/guard.sh"
LAB_OWNER=cilium-w12
NS_LAB=w12-lab
NS_ID=w12-id-lab
evidence_notice

create_lab_namespace() {
  local ns="$1" owner="$2" existing
  existing="$(lab_kube get ns "$ns" --ignore-not-found -o name)"
  [[ -z "$existing" ]] || die "$ns 네임스페이스가 이미 있다"
  lab_kube create namespace "$ns" --dry-run=client -o json |
    jq --arg label "$owner" --arg key "$LAB_OWNER_KEY" --arg owner "$LAB_OWNER" '
      .metadata.labels["study-lab"] = $label | .metadata.annotations[$key] = $owner
    ' | lab_kube create -f -
}

delete_lab_namespace() {
  local ns="$1" owner="$2" live
  live="$(lab_kube get ns "$ns" --ignore-not-found -o json)"
  [[ -n "$live" ]] || return 0
  [[ "$(jq -r '.metadata.labels["study-lab"] // ""' <<<"$live")" == "$owner" ]] ||
    die "$ns 라벨 불일치"
  owned_require namespace "$ns" || die "$ns 소유권 불일치"
  owned_delete namespace --field-selector "metadata.name=$ns" -l "study-lab=$owner"
}

require_setup() {
  require_agent
  owned_require ns "$NS_LAB" || die "E1을 먼저 끝낸다"
  local ready
  ready="$(lab_kube get ns "$NS_LAB" -o jsonpath='{.metadata.annotations.study-labs\.dev/w12-ready}')"
  [[ "$ready" == true ]] || die "E1이 완료되지 않았다. E6으로 정리한 뒤 E1을 다시 실행한다"
  owned_require -n "$NS_LAB" pod webserver || die "E1의 webserver가 필요하다"
  owned_require -n "$NS_LAB" pod test || die "E1의 test가 필요하다"
  lab_kube -n "$NS_LAB" wait --for=condition=Ready pod/webserver pod/test --timeout=0s
  WEB_IP="$(lab_kube -n "$NS_LAB" get pod webserver -o jsonpath='{.status.podIP}')"
  [[ -n "$WEB_IP" ]] || die "webserver Pod IP가 없다"
}

agent() {
  lab_kube -n kube-system exec ds/cilium -c cilium-agent -- "$@"
}

require_port_policy() {
  owned_require -n "$NS_LAB" cnp webserver-8080-only || die "E2 정책이 필요하다"
}

# 0은 HTTP 성공, 10은 대조된 정책 drop, 11은 미판정이다.
probe_port() {
  local port="$1" seconds="$2" src sport since rc=0 flows match
  src="$(lab_kube -n "$NS_LAB" get pod test -o jsonpath='{.status.podIP}')" || return 11
  [[ -n "$src" ]] || return 11
  sport=$((30000 + RANDOM % 30000))
  since="$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)" || return 11
  lab_kube -n "$NS_LAB" exec test -- curl -fsS -m "$seconds" --local-port "$sport" "http://$WEB_IP:$port/" || rc=$?
  printf '\ncurl 종료 코드=%s\n' "$rc"
  case "$rc" in
    0) return 0 ;;
    28) ;;
    *) return 11 ;;
  esac
  flows="$(agent hubble observe --since "$since" --from-ip "$src" --to-ip "$WEB_IP" \
    --protocol TCP --type drop -o json)" || return 11
  match="$(jq -ec --arg src "$src" --arg dst "$WEB_IP" --argjson sport "$sport" --argjson port "$port" '
    .flow | select(.verdict == "DROPPED" and .drop_reason_desc == "POLICY_DENIED"
      and .IP.source == $src and .IP.destination == $dst
      and .l4.TCP.source_port == $sport and .l4.TCP.destination_port == $port)
  ' <<<"$flows")" || return 11
  printf '일치한 정책 drop: %s\n' "$match"
  return 10
}
