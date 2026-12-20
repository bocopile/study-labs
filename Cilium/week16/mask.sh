#!/usr/bin/env bash
# 공유용 사본 만들기(로컬 텍스트 변환만 한다. 클러스터와 네트워크를 쓰지 않고 원본도 바꾸지 않는다).
# 사용(VM 안): bash week16/mask.sh < "$HOME/cilium-lab-evidence/<로그 파일>" > "$HOME/shared.txt"
#
# 바꾸는 것
#   - IPv4 주소: 처음 나온 순서대로 192.0.2.1, 192.0.2.2 ... (같은 주소는 같은 값, 127.0.0.1 과 0.0.0.0 은 그대로)
#   - MAC 주소: 00:00:00:00:00:00
#   - 이 VM 의 호스트 이름(lima-...)과 /home/<사용자>, /Users/<사용자> 경로
#   - Bearer 뒤의 값, token, secret, password, authorization, api key, cookie 이름 뒤 ':' 또는 '=' 다음의 값
#   - 40자 넘게 이어진 영문자·숫자·+/= 문자열(키, 인증서 본문, digest 도 같이 가려진다)
#   - PEM 블록(BEGIN ... END)
# 바꾸지 않는 것: IPv6 주소, Pod 이름, 노드 이름(kind-worker 등 이 실습의 고정 이름), 라벨, 네임스페이스, 날짜.
#   실제 클러스터의 출력이면 노드와 Pod 이름도 내부 이름이므로 직접 바꾼다.
# 이 스크립트는 보조 수단이다. 정규식 치환이라 형식이 다른 값은 지나간다. 공유 전에 결과를 직접 읽고 아래 점검 명령으로 남은 값을 찾는다.
#   grep -nE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' shared.txt
#   grep -niE 'token|secret|passw|authorization|api.?key|bearer|BEGIN' shared.txt
# sysdump zip, Hubble 플로우 파일, helm 값 파일 전체는 이 스크립트로 가려 공유할 대상이 아니다(scan-sysdump.sh 와 README 참고).
set -euo pipefail
[[ ! -t 0 ]] || { echo "사용: bash week16/mask.sh < 입력 > 출력" >&2; exit 2; }

sed -E \
  -e '/-----BEGIN [A-Z ]+-----/,/-----END [A-Z ]+-----/c\
<PEM-BLOCK-REDACTED>' \
  -e 's#/(home|Users)/[^/[:space:]]+#/\1/USER#g' \
  -e 's/lima-[A-Za-z0-9._-]+/LIMA-HOST/g' \
  -e 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/00:00:00:00:00:00/g' \
  -e 's/([bB][eE][aA][rR][eE][rR]) +[^[:space:]]+/\1 <REDACTED>/g' \
  -e 's/(([tT][oO][kK][eE][nN]|[sS][eE][cC][rR][eE][tT]|[pP][aA][sS][sS][wW][A-Za-z]*|[aA][uU][tT][hH][oO][rR][iI][zZ][aA][tT][iI][oO][nN]|[aA][pP][iI][-_ ]?[kK][eE][yY]|[cC][oO][oO][kK][iI][eE])[A-Za-z_-]*["'"'"']? *[:=] *)"?[^[:space:],;"]+/\1<REDACTED>/g' \
  -e 's#[A-Za-z0-9+/=]{40,}#<LONG-VALUE-REDACTED>#g' |
awk '
  function mask(ip) {
    if (ip == "127.0.0.1" || ip == "0.0.0.0") return ip
    if (!(ip in map)) { n++; map[ip] = "192.0.2." n }
    return map[ip]
  }
  {
    line = $0; out = ""
    while (match(line, /[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
      out = out substr(line, 1, RSTART - 1) mask(substr(line, RSTART, RLENGTH))
      line = substr(line, RSTART + RLENGTH)
    }
    print out line
  }
'
