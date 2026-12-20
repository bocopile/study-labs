#!/usr/bin/env bash
# LAB-16C-E3 (읽기 전용): L2 정책, Lease, 응답 맵. 선행: c-e0. 이 클러스터는 L2 를 켜지 않으므로 빈 결과가 정상이다
# CRD 가 없거나 조회가 실패해도 중단하지 않고 그 출력을 그대로 보인다(빈 결과와 오류를 구분해서 읽는다)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
out="$(kubectl get ciliuml2announcementpolicy 2>&1)" || echo "(조회가 실패했다. 아래 출력이 오류 메시지인지 빈 결과인지 읽는다)"
head -n 5 <<<"$out"
kubectl -n kube-system get lease -o custom-columns=NAME:.metadata.name,HOLDER:.spec.holderIdentity,DURATION:.spec.leaseDurationSeconds,RENEW:.spec.renewTime | grep -E '^NAME|cilium-l2announce' || true
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg shell -- db/show l2-announce || true
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg map list | grep -i l2_responder || echo "l2_responder 맵 없음"
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'l2-announcements|agent-liveness' || echo "l2 설정 키 없음"
