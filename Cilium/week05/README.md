# 5주차 단일 노드에서 veth 확인

실습 실행 로그는 VM의 `$HOME/cilium-lab-evidence/`에 저장된다. `LAB_EVIDENCE_DIR`로 VM 내부의 다른 절대 경로를 지정할 수 있다.

`cilium-lab` VM의 `/mnt/study-labs/Cilium`에서 순서대로 실행한다.

1. `bash week05/e1-pods.sh`로 `pod-a`, `pod-b`를 만든다. 어느 이름이든 이미 있거나 120초 안에 두 Pod가 Ready가 되지 않으면 멈춘다. `kubectl -n default describe pod pod-a pod-b`로 ImagePullBackOff와 컨테이너 상태를 확인한다.
2. `bash week05/e2-veth.sh`로 Pod와 VM의 veth 인덱스를 대조한다.
3. 이 파일럿은 E2까지 다룬다. 여기서 끝내면 `bash week05/cleanup.sh`를 실행한다. 원고의 읽기 실습을 E8까지 직접 이어갈 때는 E8 이후에 정리한다. E1이 도중에 실패했을 때도 같은 정리 명령을 쓴다.

Pod 대상은 `default` 네임스페이스로 고정했다. 생성과 삭제에 공통 소유권 확인을 사용하며, 정리는 이 실습의 Pod를 지운 뒤 두 이름이 조회되지 않는지 확인한다. E2는 Running 확인을 스크립트에서 수행한다. 실행 상태는 NOT RUN이다. E3~E9의 기존 kind 코드는 [extra](extra/README.md)에 보존했다.
