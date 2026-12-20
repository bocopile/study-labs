#!/usr/bin/env bash
# LAB-16C-E0 (읽기 전용): 3편 선행 상태 확인. 현재 context, cilium status, 앞 글의 w16-restart 네임스페이스 유무
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl config current-context
status="$(cilium status --wait)" || die "cilium status 가 정상이 아니다. 먼저 고친다"
head -n 20 <<<"$status"
owned_require ns "$NS" || echo "w16 실습 네임스페이스 없음(3편의 실습에는 지장이 없다)"
version="$(lab_helm_state | jq -er .version)" || die "Helm 릴리스를 읽지 못했다"
[[ "$version" == "$TO_VERSION" ]] || echo "경고: 차트가 $version 이다. 3편은 $TO_VERSION 을 전제로 한다(week16/e6-upgrade.sh)" >&2
