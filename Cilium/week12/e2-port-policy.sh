#!/usr/bin/env bash
# LAB-12-E2. 8080만 허용한 정책에서 9113이 응답 없이 끊기는가?
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_setup
echo "$WEB_IP"
lab_kube get cnp -A
policies="$(lab_kube -n "$NS_LAB" get cnp,networkpolicy -o name)"
cluster_policies="$(lab_kube get ccnp -o name)"
[[ -z "$policies$cluster_policies" ]] || die "w12-lab 또는 클러스터 범위에 이미 정책이 있다"

lab_kube -n "$NS_LAB" exec test -- curl -fsS -m2 "http://$WEB_IP:8080/" ||
  die "정책 적용 전 8080 요청이 실패했다"
lab_kube -n "$NS_LAB" exec test -- curl -fsS -m2 "http://$WEB_IP:9113/" ||
  die "정책 적용 전 9113 요청이 실패했다"
# [예상 - 미검증] 정책이 없으므로 두 요청 모두 본문(body-8080, body-9113)이 온다. 근거: 기본 집행 모드(default)에서 어떤 정책도 고르지 않은 endpoint는 모든 트래픽이 허용된다(v1.20.5 문서, 책 p246). 틀리면: 집행 모드가 always이거나 이 Pod에 이미 적용된 정책이 있는 것이므로 아래 else로 가서 멈추고 원인을 먼저 본다
owned_apply -n "$NS_LAB" -f - <<'EOF'
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: webserver-8080-only
spec:
  endpointSelector:
    matchLabels:
      app.kubernetes.io/name: webserver
  ingress:
    - toPorts:
        - ports:
            - port: "8080"
              protocol: TCP
EOF
lab_kube -n "$NS_LAB" get cnp

BLOCKED=0
for i in 1 2 3 4 5 6 7 8 9 10; do
  rc=0
  probe_port 9113 1 || rc=$?
  if [[ "$rc" == 10 ]]; then
    BLOCKED=1
    break
  fi
  [[ "$i" == 10 ]] || sleep 3
done
echo "9113 정책 drop 관찰=$BLOCKED (시도 $i)"
lab_kube -n "$NS_LAB" exec test -- curl -fsS -m1 "http://$WEB_IP:8080/"
rc=0
probe_port 9113 1 || rc=$?
# [예상 - 미검증] 8080은 body-8080이 오고 9113은 Connection timed out으로 끝나며 종료 코드는 0이 아니다. 근거: 책 p246 출력, 정책 맵에 9113 항목이 없으면 DROP_POLICY(v1.20.5 bpf/lib/policy.h, 소스 해석). 틀리면: BLOCKED가 0이면 10번 안에 반영되지 않은 것이거나 선택자가 Pod를 고르지 못한 것이다. 즉시 오류가 오면 시간 초과가 아니므로 본문의 서술(응답 없는 drop)과 다르고 원인은 이 확인만으로 가르지 않는다. 종료 코드의 구체적 값은 공개 근거를 확인하지 못해 예상하지 않는다

agent cilium-dbg endpoint list | grep -F -e ENDPOINT -e "$WEB_IP"
# [예상 - 미검증] WEB_IP가 있는 행이 한 줄 나오고 상태 열이 ready다. 근거: v1.20.5 수명주기 문서의 상태 정의. 틀리면: waiting-to-regenerate나 regenerating이면 재생성 중이므로 잠시 뒤 다시 읽는다. 열 이름과 순서는 실행 전에 알 수 없고, 머리글 줄이 grep에 잡히는지도 확인하지 못했다
[[ "$BLOCKED" == 1 && "$rc" == 10 ]] || die "9113의 정책 drop을 확정하지 못했다"
