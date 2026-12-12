#!/usr/bin/env bash
# 0주차와 같은 준비 판정. 마지막 검사는 CLI가 연결 테스트 객체를 생성한다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

check() {
  local title="$1"; shift
  printf '\n== %s\n' "$title"
  "$@" || die "$title 실패"
  echo "PASS $title"
}

ready() {
  lab_kube wait --for=condition=Ready node --all --timeout=120s || return
  cilium status --wait --output json | jq -e --arg version "$CILIUM_VERSION" '
    def ready: .Desired > 0 and .Ready == .Desired and .Available == .Desired and .Unavailable == 0;
    . as $status | .helm_chart_version == $version and
    all(["cilium","cilium-operator","cilium-envoy"][];
      . as $component | ($status.pod_state[$component] | ready) and
      all($status.errors[$component][]?; ((.Errors // []) | length) == 0 and ((.Warnings // []) | length) == 0)
    ) and .pods_count.all > 0 and .pods_count.all == .pods_count.by_cilium
  '
}

no_kube_proxy_log() {
  local log
  log="$(sudo journalctl -b -u k3s --no-pager)" || return
  [[ -n "$log" ]] && ! grep -Ei '(running|starting|started|start).*kube.?proxy|kube.?proxy.*(running|starting|started)' <<<"$log"
}

no_kube_services() {
  local rules
  rules="$(sudo iptables-save)" || return
  awk '/KUBE-SERVICES/ {count++} END {print count+0; exit (count != 0)}' <<<"$rules"
}

check "k3s 실행 옵션" bash -o pipefail -c 'systemctl show k3s --property=ExecStart --value | grep -E -- "(^|[[:space:]])--disable-kube-proxy([[:space:];]|$)"'
check "k3s 로그에 kube-proxy 기동 없음" no_kube_proxy_log
check "Cilium KubeProxyReplacement=True" bash -o pipefail -c 'kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep -E "^KubeProxyReplacement:[[:space:]]+True([[:space:]]|$)"'
check "iptables KUBE-SERVICES 0줄" no_kube_services
connectivity_ready() { ready && cilium connectivity test; }
check "Cilium·Operator·Envoy, Pod 관리 및 연결 테스트" connectivity_ready
