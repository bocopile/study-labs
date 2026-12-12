# 소유권은 리소스의 metadata.annotations에 기록한다. Pod identity 라벨은 건드리지 않는다.
LAB_OWNER_KEY=study-labs.dev/owner

lab_kube() {
  local args=()
  [[ -z "${LAB_KUBE_CONTEXT:-}" ]] || args+=(--context "$LAB_KUBE_CONTEXT")
  kubectl "${args[@]}" "$@"
}

owned_objects() {
  jq -c 'if .kind == "List" then .items[] else . end'
}

owned_value() {
  jq -r --arg key "$LAB_OWNER_KEY" '.metadata.annotations[$key] // ""'
}

owned_require() {
  local object
  object="$(lab_kube get "$@" -o json)" || return
  [[ "$(owned_value <<<"$object")" == "${LAB_OWNER:?실습 소유자 필요}" ]] ||
    { echo "실습 소유권 불일치: $*" >&2; return 1; }
}

# kubectl apply와 동일하게 -f 파일/-을 받는다. 기존 미표시 객체의 소유권을 가져오지 않는다.
owned_apply() {
  local scope=() manifests objects object live name version marked
  if [[ "${1:-}" == -n ]]; then
    scope=(-n "$2")
    shift 2
  fi
  manifests="$(lab_kube "${scope[@]}" create --dry-run=client -o json "$@")" || return
  objects="$(owned_objects <<<"$manifests")" || return
  [[ -n "$objects" ]] || return 1
  while IFS= read -r object; do
    name="$(jq -r '.kind + "/" + .metadata.name' <<<"$object")"
    live="$(lab_kube "${scope[@]}" get -f - --ignore-not-found -o json <<<"$object" | owned_objects)" || return
    marked="$(jq -c --arg key "$LAB_OWNER_KEY" --arg owner "${LAB_OWNER:?실습 소유자 필요}" \
      '.metadata.annotations[$key] = $owner' <<<"$object")" || return
    if [[ -z "$live" ]]; then
      lab_kube "${scope[@]}" create --save-config --field-manager=study-labs -f - <<<"$marked" || return
    else
      [[ "$(owned_value <<<"$live")" == "$LAB_OWNER" ]] ||
        { echo "기존 객체의 실습 소유권 불일치: $name" >&2; return 1; }
      version="$(jq -r '.metadata.resourceVersion' <<<"$live")" || return
      marked="$(jq -c --arg version "$version" '.metadata.resourceVersion = $version' <<<"$marked")" || return
      lab_kube "${scope[@]}" apply --field-manager=study-labs -f - <<<"$marked" || return
    fi
  done <<<"$objects"
}

# kubectl get의 리소스 인자(-n, -f, 이름, selector)를 받는다.
# UID와 resourceVersion을 삭제 조건으로 전달해 조회 뒤 교체되거나 변경된 객체를 보호한다.
owned_delete() {
  local wait=true data object objects version kind ns name uid endpoint resource options live i
  if [[ "${1:-}" == --no-wait ]]; then wait=false; shift; fi
  data="$(lab_kube get "$@" --ignore-not-found -o json)" || return
  [[ -n "$data" ]] || return 0
  objects="$(owned_objects <<<"$data")" || return
  [[ -n "$objects" ]] || return 0
  while IFS= read -r object; do
    IFS=$'\t' read -r version kind ns name uid < <(jq -r \
      '[.apiVersion,.kind,(.metadata.namespace // "-"),.metadata.name,.metadata.uid] | @tsv' <<<"$object")
    if [[ "$(owned_value <<<"$object")" != "${LAB_OWNER:?실습 소유자 필요}" ]]; then
      printf '소유권 확인 불가, 건너뜀: %s %s/%s\n' "$kind" "$ns" "$name" >&2
      continue
    fi
    case "$version" in */*) endpoint="/apis/$version";; *) endpoint="/api/$version";; esac
    resource="$(lab_kube get --raw "$endpoint" | jq -er --arg kind "$kind" \
      '.resources[] | select(.kind == $kind and (.name | contains("/") | not)) | .name')" || return
    [[ "$ns" == - ]] || endpoint+="/namespaces/$ns"
    options="$(jq -c '{apiVersion:"v1",kind:"DeleteOptions",propagationPolicy:"Background",
      preconditions:(.metadata | {uid,resourceVersion})}' <<<"$object")" || return
    lab_kube delete --raw "$endpoint/$resource/$name" -f - <<<"$options" >/dev/null || return
    printf '삭제 요청: %s %s/%s\n' "$kind" "$ns" "$name"
    if "$wait"; then
      for ((i=0; i<120; i++)); do
        live="$(lab_kube get -f - --ignore-not-found -o json <<<"$object" | owned_objects)" || return
        [[ "$(jq -r '.metadata.uid' <<<"$live")" == "$uid" ]] || break
        sleep 1
      done
      ((i < 120)) || { echo "삭제 대기 시간 초과: $kind $ns/$name" >&2; return 1; }
    fi
  done <<<"$objects"
}

owned_namespace() {
  lab_kube create namespace "$1" --dry-run=client -o json | owned_apply -f -
}

owned_run() {
  local scope=()
  if [[ "$1" == -n ]]; then scope=(-n "$2"); shift 2; fi
  lab_kube "${scope[@]}" run --dry-run=client -o json "$@" | owned_apply "${scope[@]}" -f -
}
