# 2주차 CNI 설정 확인

실습 실행 로그는 VM의 `$HOME/cilium-lab-evidence/`에 저장된다. `LAB_EVIDENCE_DIR`로 VM 내부의 다른 절대 경로를 지정할 수 있다.

`cilium-lab` VM에서 `/mnt/study-labs/Cilium`으로 이동하고 `bash week02/e3-cni-config.sh`를 실행한다. kubeconfig와 단일 노드 구성을 공통 라이브러리가 확인한다. VM의 설정 파일을 읽을 때 `sudo`가 필요하다.

원고의 순서대로 경로, 파일 목록, `05-cilium.conflist`를 읽는다. 빈 경로는 스크립트가 중단한다. 파일이 없으면 출력된 목록에서 실제 이름을 확인한다. 읽기 전용이며 실행 상태는 NOT RUN이다.
