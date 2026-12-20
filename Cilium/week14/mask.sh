#!/usr/bin/env bash
# 공유용 로그 마스킹 (로컬 텍스트 변환만 한다. 클러스터와 네트워크를 쓰지 않는다).
# 사용: week14/mask.sh < 증적로그 > 공유용.txt
# 바꾸는 것: IPv4 주소(문서용 대역 192.0.2.x, 198.51.100.x, 203.0.113.x 의 합성 값으로, 같은 주소는 같은 값으로),
#   MAC 주소, Docker 브리지 이름 br-<12자>, WireGuard 키로 보이는 44자 base64(앞 6자만 남기고 뒤는 ...), Bearer 값, 홈 경로의 사용자 이름, VM 호스트 이름.
# 한계: 정규식 치환이라 형식이 다른 값은 지나간다. 결과를 공유하기 전에 직접 훑어본다. pcap, hex 덤프, debuginfo 전체, 키 파일은
#   이 스크립트로 가려서 공유할 대상이 아니다(공유하지 않는다).
set -euo pipefail
exec perl -pe '
  BEGIN { my @nets = ("192.0.2", "198.51.100", "203.0.113"); our (%map, $n); $n = 0; our @nets = @nets; }
  s{(?<![\d.])(\d{1,3}(?:\.\d{1,3}){3})(?![\d.])}{
    my $ip = $1;
    if ($ip =~ /^(?:0\.0\.0\.0|127\.|255\.)/) { $ip }
    else {
      $map{$ip} //= do { my $i = $n++; $i < 762 ? sprintf("%s.%d", $nets[int($i / 254)], $i % 254 + 1) : "IP-" . ($i + 1) };
      $map{$ip}
    }
  }ge;
  s/\b(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}\b/xx:xx:xx:xx:xx:xx/g;
  s/\bbr-[0-9a-f]{12}\b/br-<id>/g;
  s{(?<![A-Za-z0-9+/])([A-Za-z0-9+/]{6})[A-Za-z0-9+/]{37}=(?![A-Za-z0-9+/=])}{$1...}g;
  s/(Bearer\s+)\S+/${1}<token>/g;
  s{/(Users|home)/[^/\s]+}{/$1/<user>}g;
  s/\blima-[A-Za-z0-9-]+/lima-<vm>/g;
'
