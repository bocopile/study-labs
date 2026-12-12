#!/usr/bin/env bash
# LAB-03-E4 (쓰기): L3/L4 정책과 L7 정책에서 클라이언트에 보이는 것. 선행: e3
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
step() { printf '\n== %s\n' "$*"; }
M="$(cd "$(dirname "$0")" && pwd)/manifests"

# $1 파드, $2 URL. 상태 코드와 curl 종료 코드를 함께 낸다
probe() {
  local code rc=0
  code="$(lab_kube -n default exec "$1" -- curl --max-time 3 -s -o /dev/null -w '%{http_code}' "$2")" || rc=$?
  echo "$1 $2 -> code=$code exit=$rc"
}

step "정책 전"
if [[ -n "$(lab_kube -n default get cnp policy --ignore-not-found -o name)" ]]; then
  owned_require -n default cnp policy || die "기존 policy 때문에 정책 전 대조군을 만들 수 없다"
  owned_delete -n default cnp policy
fi
owned_apply -n default -f "$M/unauthorized-client.yaml"
lab_kube -n default wait --for=condition=Ready pod/unauthorized-client --timeout=180s
probe unauthorized-client http://nginx-service
probe netshoot-client http://nginx-service
# [예상 - 미검증] 둘 다 200

step "L3/L4 정책"
owned_apply -n default -f "$M/policy.yaml"
sleep 5   # 정책 반영 대기. 결과가 다르면 몇 초 뒤 다시 실행한다
probe unauthorized-client http://nginx-service
probe netshoot-client http://nginx-service
# [예상 - 미검증] unauthorized 는 exit=28(시간 초과), netshoot 은 200

step "L7 정책으로 교체 (이름이 같아 앞 정책을 바꾼다)"
owned_apply -n default -f "$M/policy-with-l7.yaml"
sleep 5
probe netshoot-client http://nginx-service/50x.html
probe netshoot-client http://nginx-service/index.html
# [예상 - 미검증] 50x.html 은 403, index.html 은 200. 틀리면: cnp 상태와 hubble 흐름을 먼저 본다
