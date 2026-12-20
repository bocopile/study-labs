#!/usr/bin/env bash
# LAB-16-E8 (쓰기, 블로그 1편 "롤백은 무엇을 되돌리나요?" 절. 책 p327 과 v1.20.5 문서의 롤백): 1.20.5 -> 1.19.11 로 helm rollback 하고 새 연결 요청 표본을 센다. 선행: e6
# 본문 순서: e5, e1, e2, e3, e6, e8, e6(다시 1.20.5), e4, e7. e8 직전의 e6 이 CRD 스냅샷(전, 업그레이드 직후)을 상태 폴더에 남긴다.
# 롤백 전후 CRD 비교: 롤백 직전과 직후의 스냅샷을 만들어 e6 의 스냅샷과 줄 단위로 대 본다(스키마 버전 레이블, 버전 목록, 스키마 해시). 읽기만 한다.
# 복구 경로: 롤백이 실패하면 helm history 로 번호를 확인해 helm rollback 을 다시 하거나, week16/e6-upgrade.sh 로 1.20.5 로 돌아온다. 그래도 안 되면 week16/recover.sh 또는 클러스터를 다시 만든다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
need_ns
state="$(lab_state_dir)"
trap 'rc=$?; (( rc == 0 )) || echo "중단(종료 코드 $rc). helm history cilium -n kube-system 으로 상태를 보고 helm rollback 을 다시 하거나 week16/recover.sh 를 쓴다" >&2' EXIT

step "되돌릴 revision: 차트가 $FROM_VERSION 인 마지막 것"
helm history cilium -n kube-system
rev="$(helm history cilium -n kube-system -o json | jq -r --arg c "cilium-$FROM_VERSION" '[.[] | select(.chart == $c and (.status == "superseded" or .status == "deployed"))] | last | .revision // empty')"
[[ -n "$rev" ]] || die "$FROM_VERSION revision 이 없다"
echo "rollback 대상 revision=$rev (장애 복구에서는 helm history 를 눈으로 확인해 번호를 직접 적는다)"
crd_snapshot >"$state/crd-before-rollback.tsv"

baseline
t0="$(now)"; date -u +%H:%M:%S
helm rollback cilium "$rev" -n kube-system
rollout_all
date -u +%H:%M:%S
sleep 15
t1="$(now)"
cilium version
[[ "$(agent_version)" == "$FROM_VERSION" ]] || die "롤백 뒤 버전이 $(agent_version)"
crd_snapshot >"$state/crd-after-rollback.tsv"

step "CRD 비교(열: 이름, 스키마 버전 레이블, 스키마 해시. 전 = e6 직전, 후 = 롤백 직전(업그레이드 직후), 롤백 = 방금)"
pre="$state/crd-before-upgrade.tsv"
if [[ -s "$pre" ]]; then
  awk -F'\t' -v OFS='\t' '
    FNR == 1 { f++ }
    f == 1 { pre[$1] = $2 "/" $4; names[$1] = 1 }
    f == 2 { up[$1] = $2 "/" $4; names[$1] = 1 }
    f == 3 { rb[$1] = $2 "/" $4; names[$1] = 1 }
    END {
      for (k in names) {
        verdict = (rb[k] == pre[k] && up[k] != pre[k]) ? "되돌아옴" : (rb[k] == up[k] && up[k] != pre[k]) ? "되돌리지 않음(업그레이드 직후와 같음)" : (up[k] == pre[k] && rb[k] == up[k]) ? "변화 없음" : "기타"
        print k, "전=" pre[k], "후=" up[k], "롤백=" rb[k], verdict
      }
    }' "$pre" "$state/crd-before-rollback.tsv" "$state/crd-after-rollback.tsv" | LC_ALL=C sort
else
  echo "e6 의 업그레이드 전 스냅샷이 없다($pre). 롤백 직전과 직후만 비교한다"
  diff "$state/crd-before-rollback.tsv" "$state/crd-after-rollback.tsv" && echo "롤백 직전과 직후가 같다" || true
fi
echo "(판정 열은 스냅샷 줄을 대 본 것이다. 레이블이 바뀌지 않은 CRD 는 전과 후가 같아 이 비교로는 되돌림 여부를 알 수 없다)"
lab_restore_helm upgrade || echo "경고: e6 이 남긴 Helm 변경 기록을 정리하지 못했다(현재 Helm 값이 기록과 다르다). week16/recover.sh 를 보고 직접 확인한다" >&2
step "집계"
summary "$t0" "$t1"
