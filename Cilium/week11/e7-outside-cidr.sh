#!/usr/bin/env bash
# LAB-11-E7 (쓰기: 두 번째 echo 컨테이너, 대조 Pod): 정책 밖 목적지는 막히나? 선행: e6 (정책과 hr-client 가 살아 있어야 한다)
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_week11
owned_require ciliumegressgatewaypolicy hr-egress || die "hr 정책이 없거나 이 실습의 것이 아니다. e6 부터"
owned_require -n hr pod hr-client || die "hr-client 가 없거나 이 실습의 Pod 가 아니다. e6 부터"

ensure_echo cilium-echo2
server2="$(ip_of cilium-echo2)"
ensure_client
node="$(kubectl -n hr get pod hr-client -o jsonpath='{.spec.nodeName}')"
echo "server2=$server2 hr-client 노드=$node($(node_ip "$node"))"

step "정책 CIDR(/32) 밖 목적지: hr-client, 대조군 client"
start="$(since)"
kubectl -n hr exec hr-client -- curl -s -m 5 -o /dev/null -w "hr %{http_code}\n" "http://$server2:8080" || echo "hr exit=$?"
kubectl exec client -- curl -s -m 5 -o /dev/null -w "control %{http_code}\n" "http://$server2:8080" || echo "control exit=$?"
sleep 1
docker logs --since "$start" cilium-echo2
