# 14주차 공통 함수. 각 스크립트가 source 한다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
# common/kind/lib.sh는 소유자를 cilium-<폴더 이름>(cilium-week14)으로 정한다. 5주차 이후와 같이 cilium-w<번호>로 통일한다
LAB_OWNER=cilium-w14
source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/guard.sh"
