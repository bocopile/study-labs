# 12주차 스크립트가 source 한다. common/kind/lib.sh 위에 이 주차에서만 쓰는 함수를 얹는다.
source "$(dirname "${BASH_SOURCE[0]}")/../../common/kind/lib.sh"
# common/kind/lib.sh는 소유자를 cilium-<폴더 이름>으로 정한다. 5주차와 같이 cilium-w<번호>로 통일한다(본편 k3s 실습과 같은 값, 클러스터가 달라 겹치지 않는다)
LAB_OWNER=cilium-w12
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
NS_BOOK=w12-book; NS_METRICS=metrics
TABLE_FAIL=0
source "$W/guard.sh"
evidence_notice

# 네임스페이스도 생성 시 소유권을 기록한다.
ensure_ns() { owned_namespace "$1"; }
delete_ns() { owned_delete namespace "$1"; }

# 파드가 있는 노드의 cilium 에이전트 파드 이름. 다중 노드라 ds/cilium 은 쓰지 않는다
agent_of() {
  local node
  node="$(kubectl -n "$1" get pod "$2" -o jsonpath='{.spec.nodeName}')"
  kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$node" -o jsonpath='{.items[0].metadata.name}'
}

# IP:포트 후보에 Service 주소와 해당 Service 포트의 EndpointSlice 백엔드를 모두 넣는다.
drop_targets() {
  local ns="$1" pod="$2" url="$3" host port scheme ips services svc name space slices ip
  shift 3
  scheme="${url%%://*}"
  host="${url#*://}"; host="${host%%/*}"
  port="${host##*:}"
  if [[ "$host" == "$port" ]]; then
    if [[ "$scheme" == https ]]; then port=443; else port=80; fi
  else
    host="${host%:*}"
  fi
  if [[ "$host" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
    ips="$host"
  elif [[ "$host" != *.* || "$host" == *.svc || "$host" == *.svc.cluster.local ]]; then
    IFS=. read -r name space _ <<<"$host"
    ips="$(lab_kube -n "${space:-$ns}" get svc "$name" -o jsonpath='{.spec.clusterIP}')" || return
  else
    ips="$(lab_kube -n "$ns" exec "$pod" "$@" -- getent ahostsv4 "$host" | awk '{print $1}' | sort -u)" || return
  fi
  [[ -n "$ips" ]] || return 1
  services="$(lab_kube get svc -A -o json)" || return
  while IFS= read -r ip; do
    jq -cn --arg ip "$ip" --argjson port "$port" '{ip:$ip,port:$port}' || return
    svc="$(jq -c --arg ip "$ip" --argjson port "$port" '
      .items[] | select(.spec.clusterIP == $ip) |
      {name:.metadata.name,ns:.metadata.namespace,ports:[.spec.ports[] | select(.port == $port and .protocol == "TCP") | .name // ""]}
    ' <<<"$services")" || return
    [[ -n "$svc" ]] || continue
    name="$(jq -r .name <<<"$svc")"; space="$(jq -r .ns <<<"$svc")"
    slices="$(lab_kube -n "$space" get endpointslices -l "kubernetes.io/service-name=$name" -o json)" || return
    jq -c --argjson svc "$svc" '
      .items[] | (.ports[] | select(.protocol == "TCP" and (.name // "" | IN($svc.ports[]))) | .port) as $port |
      .endpoints[].addresses[] | {ip:.,port:$port}
    ' <<<"$slices" || return
  done <<<"$ips"
}

# 같은 시도에서 고른 source port와 시간, 출발 Pod IP, 목적 IP/port가 일치하는 정책 drop만 인정한다.
policy_drop() {
  local since="$1" src="$2" sport="$3" targets="$4" agents agent flows match
  agents="$(lab_kube -n kube-system get pod -l k8s-app=cilium -o name)" || return
  while IFS= read -r agent; do
    [[ -n "$agent" ]] || continue
    flows="$(lab_kube -n kube-system exec "$agent" -c cilium-agent -- hubble observe       --since "$since" --from-ip "$src" --protocol TCP --type drop -o json)" || continue
    match="$(jq -sc --arg src "$src" --argjson sport "$sport" --argjson targets "$targets" '
      map(.flow | select(.verdict == "DROPPED" and .drop_reason_desc == "POLICY_DENIED"
        and .IP.source == $src and .l4.TCP.source_port == $sport)
        | . as $flow | select(any($targets[]; .ip == $flow.IP.destination and .port == $flow.l4.TCP.destination_port)))
      | first // empty
    ' <<<"$flows")" || continue
    if [[ -n "$match" ]]; then
      printf '일치한 정책 drop (%s): %s\n' "$agent" "$match"
      return 0
    fi
  done <<<"$agents"
  return 1
}

# 사용: expect <allow|deny> <설명> <명령...>. deny에는 출발점과 URL을 받는 http를 사용한다.
expect() {
  local want="$1" desc="$2" got="" rc i mark=OK since src targets sport
  shift 2
  if [[ "$want" == deny ]]; then
    [[ "$1" == http ]] || die "deny 판정에는 http <namespace> <pod> <url>이 필요하다"
    src="$(lab_kube -n "$2" get pod "$3" -o jsonpath='{.status.podIP}')" || die "출발 Pod IP 조회 실패"
    targets="$(drop_targets "${@:2}" | jq -esc 'select(length > 0)')" || die "drop 대조에 필요한 목적 주소 조회 실패"
    [[ -n "$src" ]] || die "출발 Pod IP가 없다"
  fi
  for i in $(seq 10); do
    rc=0
    if [[ "$want" == deny ]]; then
      sport=$((30000 + RANDOM % 30000))
      since="$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)"
      LAB_CURL_PORT="$sport" "$@" >/dev/null 2>&1 || rc=$?
    else
      "$@" >/dev/null 2>&1 || rc=$?
    fi
    case $rc in
      0) got=allow ;;
      28)
        got=timeout-unconfirmed
        if [[ "$want" == deny ]] && policy_drop "$since" "$src" "$sport" "$targets"; then got=deny; fi ;;
      *) got="error($rc)" ;;
    esac
    [[ "$got" == "$want" ]] && break
    sleep 2
  done
  [[ "$got" == "$want" ]] || { mark=FAIL; TABLE_FAIL=$((TABLE_FAIL + 1)); }
  printf '%-4s 기대=%-5s 실제=%s %s\n' "$mark" "$want" "$got" "$desc"
}
verdict() {
  [[ $TABLE_FAIL -eq 0 ]] || die "허용/차단 표 불일치 ${TABLE_FAIL}건"
  echo "판정: 허용/차단 표 전부 일치"
}
# $1 네임스페이스, $2 파드, $3 URL, 이후는 kubectl exec 옵션
http() {
  local ns="$1" pod="$2" url="$3" args=()
  shift 3
  [[ -z "${LAB_CURL_PORT:-}" ]] || args+=(--local-port "$LAB_CURL_PORT")
  lab_kube -n "$ns" exec "$pod" "$@" -- curl -4 -sS -k -o /dev/null -m 2 "${args[@]}" "$url"
}
