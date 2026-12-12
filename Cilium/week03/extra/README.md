# 3주차 책 확장 시연: kind 3노드

kind 3노드(control-plane 1, worker 2)에 Cilium 1.20.5를 설치하고 샘플 앱, L3/L4와 L7 정책, Hubble을 확인한다.

```bash
# cilium-book VM 안, Cilium/ 에서
common/kind/up.sh week03/extra/extra
week03/extra/e1-status.sh
week03/extra/e2-kpr-detect.sh
week03/extra/e3-sample-app.sh
week03/extra/e4-policy.sh
week03/extra/e5-hubble.sh
week03/extra/cleanup.sh
common/kind/down.sh
```

실행 출력은 기본적으로 VM의 `$HOME/cilium-lab-evidence/`에 남는다.

## 블로그·책과 다른 점

| 항목 | 다른 점 |
| --- | --- |
| 노드 | 블로그 실습은 k3s 단일 노드(`cilium-lab`), 여기는 책과 같은 kind 3노드다. 파드 사이가 노드 간 경로가 된다 |
| 버전 | 책은 Cilium 1.18, 여기는 1.20.5 |
| E1 | k3s containerd 설정 확인은 빼고 kind 노드 컨테이너의 CNI 설정을 본다 |
| E2 | 원래 질문(k3s에서 왜 `True`인가)은 kind에서 재현되지 않는다. kube-proxy가 있는 대조군으로만 쓴다 |
| E5 | 단일 노드 전제의 "`to-overlay` 없음" 예상은 적용하지 않는다 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| E1~E5, cleanup | NOT RUN |

정적 검사만 했다. 예상값은 블로그와 책에서 가져온 것이고 실행 결과가 아니다.
