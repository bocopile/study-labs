#!/usr/bin/env bash
# LAB-16C-E3 (읽기 전용): L2 정책, Lease, 응답 맵. 선행: c-e0. 이 클러스터는 L2 를 켜지 않으므로 빈 결과가 정상이다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
kubectl get ciliuml2announcementpolicy 2>&1 | head -n 5
kubectl -n kube-system get lease -o custom-columns=NAME:.metadata.name,HOLDER:.spec.holderIdentity,DURATION:.spec.leaseDurationSeconds,RENEW:.spec.renewTime | grep -E '^NAME|cilium-l2announce'
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg shell -- db/show l2-announce || true
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg map list | grep -i l2_responder || echo "l2_responder 맵 없음"
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'l2-announcements|agent-liveness' || echo "l2 설정 키 없음"
# [예상 - 미검증] No resources found, Lease 는 머리글만
