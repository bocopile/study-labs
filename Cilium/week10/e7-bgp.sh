#!/usr/bin/env bash
# LAB-10-E7 (쓰기): FRR 와 BGP 세 자원. L2 정책이 없는 상태에서 한다(cleanup.sh 또는 새 클러스터 뒤)
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_env_b
require_kpr
bgp_pool_outside_kind || blocked "BGP 풀 $BGP_POOL_CIDR 이 kind 서브넷 안에 있다. BGP_POOL_CIDR 로 서브넷 밖 대역을 지정한다"

[[ -z "$(kubectl get ciliuml2announcementpolicy -o name 2>/dev/null)" ]] || die "L2 정책이 있다. L2 와 BGP 는 따로 한다. cleanup.sh 를 먼저 실행한다"
step "변경 전 값"
cilium config view | grep -i bgp || echo "(bgp 키 없음)"

step "BGP 켜기"
set_values bgp --set bgpControlPlane.enabled=true

step "FRR 컨테이너 (kind 네트워크)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
rm_container w10-frr || die "w10-frr 가 이 실습의 컨테이너가 아니다(소유 라벨 또는 기록된 ID 불일치). 직접 확인한다"
frr_id="$(docker run -d --name w10-frr --label lab=cilium-w10 --network kind --privileged "$FRR_IMAGE")" || die "w10-frr 를 만들지 못했다"
record_container w10-frr "$frr_id"
frr_ip="$(node_ip w10-frr)"
sed -e "s/FRR_IP/$frr_ip/; s/NEIGHBOR1/$(node_ip kind-worker)/g; s/NEIGHBOR2/$(node_ip kind-worker2)/g" "$W/frr/frr.conf.template" > "$tmp/frr.conf"
cp "$W/frr/daemons" "$W/frr/vtysh.conf" "$tmp/"
chmod 644 "$tmp"/*
for f in frr.conf daemons vtysh.conf; do docker cp "$tmp/$f" "w10-frr:/etc/frr/$f"; done
docker restart w10-frr >/dev/null

step "풀, 앱, 자원"
apply_pool bgp-pool "$BGP_POOL_CIDR" bgp
owned_apply -n default -f "$M/app.yaml" -f "$M/service-bgp.yaml"
kubectl -n default rollout status deployment/httpd --timeout=180s
owned_apply -f "$M/bgp.yaml"
owned_apply -f - <<YAML
apiVersion: cilium.io/v2
kind: CiliumBGPClusterConfig
metadata:
  name: frr
spec:
  nodeSelector:
    matchExpressions:
      - {key: node-role.kubernetes.io/control-plane, operator: DoesNotExist}
  bgpInstances:
    - name: instance-64512
      localASN: 64512
      peers:
        - name: peer-64512-frr
          peerASN: 64512
          peerAddress: $frr_ip
          peerConfigRef: {name: peer-config}
YAML
up() { [[ "$(docker exec w10-frr vtysh -c 'show bgp ipv4 unicast summary json' | grep -cE '"state": ?"Established"')" == 2 ]]; }
wait_for 120 up || { docker exec w10-frr vtysh -c 'show bgp summary'; die "세션 2개가 서지 않았다"; }
docker exec w10-frr vtysh -c 'show bgp summary'
kubectl -n default get svc httpd-bgp
