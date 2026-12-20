#!/usr/bin/env bash
# LAB-12-E2. 8080만 허용한 정책에서 9113이 응답 없이 끊기는가? (환경 A, 쓰기: CiliumNetworkPolicy webserver-8080-only. 선행: E1)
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

agent cilium-dbg endpoint list | grep -F -e ENDPOINT -e "$WEB_IP"
[[ "$BLOCKED" == 1 && "$rc" == 10 ]] || die "9113의 정책 drop을 확정하지 못했다"
