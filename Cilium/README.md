# Cilium 실습

기본 환경은 Apple Silicon Mac의 Lima에서 실행하는 Ubuntu 26.04 arm64 VM이다. VM 한 대에 k3s 노드 한 대를 구성한다. VM 리소스는 4 CPU, 8GiB 메모리, 40GiB 디스크다.

- [기본 환경 생성과 doctor 실행](common/README.md)
- [Lima 정의](vm/cilium-lab.yaml)와 [Cilium Helm 값](vm/cilium-lab-values.yaml)
- k3s v1.36.7+k3s1, Cilium 1.20.5, Cilium CLI v0.20.3, Helm v3.19.0, Hubble CLI v1.20.5
- cluster-pool `10.42.0.0/16`(노드당 /24), VXLAN, kube-proxy 대체, Hubble Relay 비활성

## 블로그 파일럿

[실습 대응표](LABS.md)에서 2·3·4·5·12주차의 실행 파일과 선행 조건을 확인한다. 실행 순서는 각 주차 README에 있다.

## 책 확장 시연

책 시연 스크립트는 주차별 README에서 확인한다. 파일럿 주차의 기존 kind 예제는 `extra/`에 있다. 예제 출처는 [isovalent/cilium-up-and-running](https://github.com/isovalent/cilium-up-and-running)이며 [MIT 고지](LICENSE)를 포함한다.

```bash
# Mac의 study-labs 루트에서
limactl start --name=cilium-book --tty=false Cilium/vm/cilium-book.yaml
limactl shell cilium-book
cd "/Users/<호스트 사용자>/IdeaProjects/study-labs/Cilium"

# VM 안에서 단일 kind 클러스터 예시
common/kind/up.sh week03/extra
week03/extra/e1-status.sh
```

책 VM은 8 CPU, 24GiB, 100GiB를 쓴다. 주차별 선행 조건은 각 README와 스크립트 헤더를 따른다. kind 삭제는 `common/kind/up.sh`의 로컬 생성 기록과 현재 노드 ID가 일치할 때만 진행한다. 설정을 변경하는 실습은 같은 클러스터에서 한 번에 하나씩 실행한다. 13주차 정리에서는 인증서 컨트롤러가 생성한 Secret의 수명은 컨트롤러에 맡긴다. 설치 후 남은 책 시연용 CRD는 소유한 책 클러스터를 내릴 때 정리된다.

**실행 상태는 기본 환경, doctor, 모든 주차 실습과 정리 스크립트가 NOT RUN이다.** `[예상 - 미검증]`은 실행 결과와 구분한다.
