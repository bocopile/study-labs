#!/usr/bin/env bash
# LAB-06B-E1 (쓰기, w6b 네임스페이스만): 어피니티를 켜기 전과 뒤에 응답한 Pod를 센다. 복구는 part2/cleanup.sh
# 앞글의 w6와 무관하다(w6b를 따로 만든다). 이미지를 외부 레지스트리에서 받는다.
source "$(dirname "$0")/../lib-week.sh"
LAB_OWNER=cilium-w06b
NS=w6b
require_lima
record "$0" "$@"
require_env_a
M="$(cd "$(dirname "$0")" && pwd)/manifests"

count_hosts() {
  lab_kube -n "$NS" exec client -- sh -c 'for i in $(seq 10); do curl -s -m 3 podinfo:9898 | grep hostname; done' | sort | uniq -c || true
}

step "사전 점검: w6b가 없어야 한다"
[[ -z "$(lab_kube get namespace "$NS" --ignore-not-found -o name)" ]] ||
  die "$NS 네임스페이스가 이미 있다. 이 실습이 만든 것이면 bash week06/part2/cleanup.sh, 아니면 직접 확인한다"

step "w6b, podinfo 2개, Service podinfo:9898, client"
create_lab_namespace "$NS" cilium-w06b
owned_apply -n "$NS" -f "$M/w6b.yaml"
lab_kube -n "$NS" rollout status deployment/podinfo --timeout=180s ||
  die "podinfo가 준비되지 않았다. kubectl -n w6b get pods, get events를 읽는다. 이미지를 받지 못했으면 매니페스트의 태그를 확인한다"
lab_kube -n "$NS" wait --for=condition=Ready pod/client --timeout=180s ||
  die "client가 Ready가 되지 않았다. kubectl -n w6b get events를 읽는다"
lab_kube annotate namespace "$NS" study-labs.dev/w6b-ready=true --overwrite

step "어피니티 전: 요청 10번의 hostname 집계"
BEFORE="$(count_hosts)"
printf '%s\n' "$BEFORE"

step "변수 하나: sessionAffinity=ClientIP"
owned_require -n "$NS" service podinfo || die "podinfo Service의 소유 표시가 맞지 않는다"
lab_kube -n "$NS" patch service podinfo -p '{"spec":{"sessionAffinity":"ClientIP"}}'

step "어피니티 뒤: 같은 집계"
AFTER="$(count_hosts)"
printf '%s\n' "$AFTER"

step "판정 근거"
nb="$(grep -c . <<<"$BEFORE" || true)"
na="$(grep -c . <<<"$AFTER" || true)"
echo "OBSERVED: 어피니티 전 서로 다른 hostname $nb 개, 뒤 $na 개"
echo "EXPECTED(예측, 실행 결과 아님): 전에는 이름 둘로 나뉘고 뒤에는 한 이름이 10(소켓 LB 경로면 클라이언트 네임스페이스 쿠키가 기준)"
if (( nb < 2 )); then
  echo "판정 보류: 전에도 이름이 둘로 나뉘지 않았다. 두 Pod가 모두 Ready인지 보고(10번 요청이 우연히 한쪽으로 갈 수도 있다) 다시 실행한다"
elif (( na == 1 )); then
  echo "판정: 어피니티를 켠 뒤 한 Pod로 고정됐다"
else
  echo "판정: 켠 뒤에도 나뉜다. cilium-dbg service list의 해당 항목을 본다"
  agent cilium-dbg service list | grep -F -A2 "$(lab_kube -n "$NS" get svc podinfo -o jsonpath='{.spec.clusterIP}')" || true
fi
echo "정리: bash week06/part2/cleanup.sh. 다음: part2/e2-lbipam.sh(선택, 클러스터 범위 풀을 만든다)"
