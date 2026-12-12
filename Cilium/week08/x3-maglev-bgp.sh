#!/usr/bin/env bash
# 블로그에 없는 책 시연 (쓰기, 끝에서 원복): BGP 로 광고한 LB IP 에서 두 노드의 Maglev 선택이 같은가(책 p165~). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

require_kernel 5.10 CONFIG_BPF_SYSCALL
tmp="$(mktemp -d)"
revert() {
  rm -rf "$tmp"
  rm_container w8-frr; rm_container w8-client
  owned_delete ciliumbgpclusterconfig frr || true
  owned_delete -n default -f "$M/maglev.yaml" || true
  restore_maglev_labels || echo "노드 라벨 복구 보류" >&2
  lab_restore_helm maglev-bgp
}
trap revert EXIT

step "라벨, 값, FRR"
for node in kind-worker kind-worker2; do lab_change_metadata "$node-maglev" node "$node" labels maglev-backend true; done
for node in kind-worker3 kind-worker4; do lab_change_metadata "$node-bgp" node "$node" labels cilium-bgp-peering true; done
set_values maglev-bgp --set loadBalancer.mode=dsr --set loadBalancer.algorithm=maglev --set bgpControlPlane.enabled=true
n1="$(node_ip kind-worker3)"; n2="$(node_ip kind-worker4)"
rm_container w8-frr; rm_container w8-client
docker create --name w8-frr --label lab=cilium-w08 --network kind --privileged "$FRR_IMAGE" >/dev/null
docker start w8-frr >/dev/null
frr_ip="$(node_ip w8-frr)"
sed -e "s/FRR_IP/$frr_ip/; s/NEIGHBOR1/$n1/g; s/NEIGHBOR2/$n2/g" "$W/frr/frr.conf.template" > "$tmp/frr.conf"
cp "$W/frr/daemons" "$W/frr/vtysh.conf" "$tmp/"
chmod 644 "$tmp"/*
for f in frr.conf daemons vtysh.conf; do docker cp "$tmp/$f" "w8-frr:/etc/frr/$f"; done
docker restart w8-frr >/dev/null

step "Cilium BGP 와 앱"
owned_apply -n default -f "$M/maglev.yaml"
owned_apply -f - <<YAML
apiVersion: cilium.io/v2
kind: CiliumBGPClusterConfig
metadata:
  name: frr
spec:
  nodeSelector:
    matchLabels: {cilium-bgp-peering: "true"}
  bgpInstances:
    - name: "64513"
      localASN: 64513
      peers:
        - name: frr
          peerASN: 64512
          peerAddress: $frr_ip
          peerConfigRef: {name: frr}
YAML
kubectl -n default rollout status deployment/echo --timeout=180s
vip() { kubectl -n default get svc echo-lb -o jsonpath='{.status.loadBalancer.ingress[0].ip}'; }
up() { [[ "$(docker exec w8-frr vtysh -c 'show bgp ipv4 unicast summary json' | grep -cE '"state": ?"Established"')" == 2 ]] && [[ -n "$(vip)" ]]; }
wait_for 120 up || { docker exec w8-frr vtysh -c 'show bgp summary'; die "BGP 세션 2개와 LB IP 가 준비되지 않음"; }
ip="$(vip)"
docker exec w8-frr vtysh -c 'show bgp summary' -c 'show ip route bgp'
status_line 'Backend Selection|Mode'
# [예상 - 미검증] 이웃 2개 Established, $ip/32 의 next hop 에 두 노드. 근거: 책 p166~

step "같은 출발지 포트를 두 노드로 보낸다"
docker run -d --name w8-client --label lab=cilium-w08 --network kind --cap-add NET_ADMIN "$NETSHOOT" sleep infinity >/dev/null
for port in 40001 40002 40003 40004 40005 40006 40007 40008; do
  line="port=$port"
  for hop in "$n1" "$n2"; do
    docker exec w8-client ip route replace "$ip/32" via "$hop"
    got="$(docker exec w8-client curl -m 3 -s --http1.0 --local-port "$port" "http://$ip:8080" | grep 'Request served by' | awk '{print $4}')" || got=FAIL
    line="$line via($hop)=${got:-FAIL}"
  done
  echo "$line"
done
# [예상 - 미검증] 각 줄의 두 값이 같고, 포트를 바꾸면 백엔드가 달라질 수 있다. 근거: 모든 에이전트가 같은 seed 와 표 크기를 쓴다(kubeproxy-free 문서의 Maglev)
# 틀리면: 두 값이 다르면 두 노드의 status(Backend Selection)와 service list 를 본다. FAIL 은 선택 결과가 아니라 요청 실패다
