# 4주차 PodCIDR 확인

실습 실행 로그는 VM의 `$HOME/cilium-lab-evidence/`에 저장된다. `LAB_EVIDENCE_DIR`로 VM 내부의 다른 절대 경로를 지정할 수 있다.

`cilium-lab` VM에서 `/mnt/study-labs/Cilium`으로 이동하고 `bash week04/e1-podcidr.sh`를 실행한다. kubeconfig와 단일 노드 구성 확인을 추가했다. 이어서 원고 순서대로 Cilium 설정, CiliumNode, Kubernetes Node, 오퍼레이터 오류와 에이전트 IPAM 상태를 읽는다.

에이전트 대상은 원고의 `ds/cilium` 그대로다. 이름이 다르면 `kubectl -n kube-system get ds`에서 이름을 확인한다. 읽기 전용이며 실행 상태는 NOT RUN이다.
