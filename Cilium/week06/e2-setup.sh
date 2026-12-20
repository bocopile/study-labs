#!/usr/bin/env bash
# LAB-06-E2 (쓰기, w6 네임스페이스만): httpd 2개와 Service, netshoot 클라이언트를 만든다. 복구는 cleanup.sh(E8)
# 이미지를 외부 레지스트리에서 받는다.
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"
require_env_a
M="$(cd "$(dirname "$0")" && pwd)/manifests"

step "사전 점검: w6가 없어야 한다(있으면 무엇인지 확인하고 정리한 뒤 시작한다)"
[[ -z "$(lab_kube get namespace "$NS" --ignore-not-found -o name)" ]] ||
  die "$NS 네임스페이스가 이미 있다. 이 실습이 만든 것이면 bash week06/cleanup.sh, 아니면 직접 확인한다"

step "w6, httpd Deployment 2개, Service httpd:80, netshoot-client"
create_lab_namespace "$NS" cilium-w06
owned_apply -n "$NS" -f "$M/w6.yaml"
lab_kube -n "$NS" rollout status deploy/httpd --timeout=180s ||
  die "httpd가 준비되지 않았다. kubectl -n w6 get pods, get events로 스케줄링, 이미지 받기, 컨테이너 시작, 네트워크 중 어디인지 가른다"
lab_kube -n "$NS" wait --for=condition=Ready pod --all --timeout=180s ||
  die "Pod가 Ready가 되지 않았다. kubectl -n w6 get pods, get events를 읽는다. 정리는 bash week06/cleanup.sh"
lab_kube annotate namespace "$NS" study-labs.dev/w6-ready=true --overwrite

step "관찰"
lab_kube -n "$NS" get pods -o wide
lab_kube -n "$NS" get svc httpd
echo "다음: bash week06/e3-maps.sh"
