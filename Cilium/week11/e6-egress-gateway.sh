#!/usr/bin/env bash
# LAB-11-E6 (쓰기: Egress Gateway, 노드 라벨, 보조 IP, 정책, Pod): 출발지와 노드별 bpf egress list
# 선행: common/kind/up.sh week11. e7 을 이어 한 뒤 cleanup.sh 로 되돌린다(이 스크립트는 되돌리지 않는다).
# hr 은 블로그, sales 는 책 p231~p236 의 두 번째 테넌트다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

ensure_echo cilium-echo
server="$(ip_of cilium-echo)"
# kind 네트워크의 IPv4 대역에서 egress IP 두 개(.0.100, .0.101)를 정한다
subnet="$(docker network inspect kind -f '{{range .IPAM.Config}}{{println .Subnet}}{{end}}' | grep -v : | grep . | head -n1)"
read -r ip_hr ip_sales prefix < <(python3 -c '
import sys, ipaddress
n = ipaddress.ip_network(sys.argv[1]); print(n[100], n[101], n.prefixlen)' "$subnet")
echo "subnet=$subnet server=$server hr=$ip_hr sales=$ip_sales"
for c in $(docker ps --filter network=kind --format '{{.Names}}'); do
  [[ "$(ip_of "$c")" == "$ip_hr" || "$(ip_of "$c")" == "$ip_sales" ]] && die "$c 가 egress IP 후보를 쓰고 있다"
done

step "바꾸기 전 Helm 값 (복구 기준)"
helm -n kube-system get values cilium -o yaml

step "Egress Gateway 켜기 (KPR 과 BPF masquerade 필요. ip-masq-agent 는 끈다)"
apply_cilium egress --set egressGateway.enabled=true --set bpf.masquerade=true --set kubeProxyReplacement=true \
  --set ipMasqAgent.enabled=false
cilium config view | grep -E 'enable-ipv4-masquerade|enable-bpf-masquerade|enable-egress-gateway'
# [예상 - 미검증] 셋 다 true. 틀리면: 값 미반영이므로 진행하지 않는다

step "gateway 노드 라벨과 보조 IP"
lab_change_metadata egress-hr node kind-worker3 labels egress-gw hr
lab_change_metadata egress-sales node kind-worker4 labels egress-gw sales
add_egress_ip kind-worker3 "$ip_hr/$prefix"
add_egress_ip kind-worker4 "$ip_sales/$prefix"

step "테넌트와 정책"
for t in hr sales; do
  kubectl create namespace "$t" --dry-run=client -o json |
    jq --arg name "$t" '.metadata.labels.name = $name' | owned_apply -f -
done
sed -e "s/__SERVER_IP__/$server/" -e "s/__EGRESS_IP__/$ip_hr/" "$W11/manifests/egress-policy-hr.yaml" | owned_apply -f -
sed -e "s/__SERVER_IP__/$server/" -e "s/__EGRESS_IP__/$ip_sales/" "$W11/manifests/egress-policy-sales.yaml" | owned_apply -f -
owned_apply -f "$W11/manifests/tenant-pods.yaml"
kubectl -n hr wait --for=condition=Ready pod/hr-client --timeout=120s
kubectl -n sales wait --for=condition=Ready pod/sales-client --timeout=120s
kubectl get pod -A -o wide | grep -E 'hr-client|sales-client'
# [중지 조건] hr-client 가 gateway 노드(kind-worker3)에 있으면 아래 예상이 성립하지 않는다(nodeName 으로 고정했다)

step "접속 전: 두 노드의 egress 맵에 hr-client 행이 생길 때까지 기다린다"
hr_pod="$(kubectl -n hr get pod hr-client -o jsonpath='{.status.podIP}')"
for node in kind-worker kind-worker3; do
  agent="$(agent_on "$node")"
  for _ in $(seq 30); do
    kubectl -n kube-system exec "$agent" -c cilium-agent -- cilium-dbg bpf egress list | grep -q "$hr_pod" && break
    sleep 2
  done
  echo "-- $node ($agent)"
  kubectl -n kube-system exec "$agent" -c cilium-agent -- cilium-dbg bpf egress list
done
# [예상 - 미검증] Gateway IP 는 kind-worker3 의 노드 IP. Egress IP 열은 출발 노드에서 0.0.0.0, gateway 노드에서 hr IP.
# 근거: 책 p236, 문서 Troubleshooting. 열은 다섯 개(Egress Ifindex 포함, v1.20.5 bpf_egress_list.go).
# 틀리면: 행이 없으면 접속하지 말고 라벨, 선택자, operator 로그를 본다
echo "kind-worker3=$(node_ip kind-worker3)"

step "접속"
start="$(since)"
for t in hr sales; do
  kubectl -n "$t" exec "$t-client" -- curl -s -m 5 -o /dev/null -w "$t %{http_code}\n" "http://$server:8080" || echo "$t exit=$?"
done
sleep 1
docker logs --since "$start" cilium-echo
# [예상 - 미검증] 출발지가 hr 은 hr IP, sales 는 sales IP. 근거: 책 p236. 틀리면: 선택자, 보조 IP, 적용 지연

step "gateway 노드의 NAT 통계 (30초마다 갱신)"
sleep 35
kubectl -n kube-system exec "$(agent_on kind-worker3)" -c cilium-agent -- cilium-dbg shell -- db/show nat-stats
# [예상 - 미검증] EgressIP 가 hr IP 이고 RemoteAddr 가 서버:8080 인 TCP 행(사라졌을 수 있다). 근거: 문서 출력 형식.
# 행이 없어도 접속 실패로 판정하지 않는다
