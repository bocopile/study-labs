#!/usr/bin/env bash
# LAB-14-E5 정리 (삭제, 환경 B): e4 의 Pod 와 캡처 컨테이너를 지우고 암호화 설정을 변경 전 값으로 복구한다. 클러스터는 common/kind/down.sh
# 지우는 것: 소유 표시(study-labs.dev/owner=cilium-w14)가 있고 UID 와 resourceVersion 이 같은 Pod 3개, 라벨 lab=cilium-w14 인 캡처 컨테이너 w14-cap.
# 되돌리는 것: e2, e4 가 lab_change_helm 으로 바꾼 encryption 값(기록이 있을 때만). 손 명령으로 켠 값은 복구하지 않고 아래에서 알린다.
# 지우지 않는 것: 증적 폴더의 pcap, hex 덤프, 로그. 공유하지 않는 파일이라 직접 확인하고 지운다.
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

cap="$(docker ps -aq --filter 'name=^/w14-cap$' --filter 'label=lab=cilium-w14')"
[[ -z "$cap" ]] || docker rm -f "$cap" >/dev/null
owned_delete -f "$W14/manifests/web.yaml" -f "$W14/manifests/client.yaml" -f "$W14/manifests/client-host.yaml"
lab_restore_helm wireguard
step "잔여 확인"
cilium status
kubectl get pod
docker exec "$NODE1" ip link show cilium_wg0 2>&1 || true   # 원래 값으로 복구한 뒤 장치 상태를 기록한다
if wg_on; then
  echo "암호화가 아직 켜져 있다. 이 스크립트 밖(손 명령)에서 켰다면 본문의 끄는 명령으로 직접 끈다"
fi
echo "pcap 폴더는 남아 있다(공유 금지): ${LAB_EVIDENCE_DIR:-$HOME/cilium-lab-evidence}/w14-pcap-*"
