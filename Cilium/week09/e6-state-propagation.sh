#!/usr/bin/env bash
# LAB-09-E6 (읽기 전용, 새 ID): 원격의 노드, IP, identity, 백엔드가 에이전트에 보이나? 선행: e5
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh

agent() { kn red exec ds/cilium -c cilium-agent -- "$@"; }
remote='10\.[23]\.'   # green, blue 의 풀

step "원격 클러스터 동기화 상태"
agent cilium-dbg status --all-clusters | sed -n '/ClusterMesh/,+30p'
step "노드"
agent cilium-dbg node list
step "ipcache 의 원격 Pod IP"
agent cilium-dbg bpf ipcache list | grep -E "$remote"
step "원격 identity"
agent cilium-dbg identity list | grep -E 'io\.cilium\.k8s\.policy\.cluster=(green|blue)'
step "백엔드 테이블과 LB 맵"
agent cilium-dbg shell -- db/show backends | grep -E "$remote"
agent cilium-dbg bpf lb list | grep -E "$remote"
