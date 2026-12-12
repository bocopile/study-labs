#!/usr/bin/env bash
# LAB-11-E1 (읽기 전용): masquerading 모드, KPR, 커널. 선행: common/kind/up.sh week11
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

step "상태 줄과 커널"
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep -E 'Masquerading|KubeProxyReplacement'
uname -r
# [예상 - 미검증] Masquerading 은 IPTables 형식. 근거: values.yaml 에 bpf.masquerade 가 없고 책 p224. 틀리면: helm get values
# [예상 - 미검증] KubeProxyReplacement True. 근거: values.yaml. 틀리면: BPF masquerade 와 Egress Gateway 전제가 없다
# [예상 - 미검증] 커널 5.10 이상. 근거: 문서 요구. 틀리면: 문서 요구와 이 환경이 다르다

step "egress 노드의 라벨과 taint"
kubectl get nodes -o custom-columns='NAME:.metadata.name,EGRESS:.metadata.labels.egress-node,TAINT:.spec.taints[*].key'
# [예상 - 미검증] kind-worker3, kind-worker4 만 egress-node=true 와 egress-gw taint. 틀리면: kind.yaml 의 패치가 적용되지 않았다
