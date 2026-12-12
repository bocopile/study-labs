# 버전과 이름은 여기 한 곳에서만 바꾼다. 다른 스크립트가 source 한다.
export CILIUM_VERSION="${CILIUM_VERSION:-1.20.5}"
export CILIUM_CLI_VERSION="v0.20.3"
export HUBBLE_VERSION="v1.20.5"
export KIND_VERSION="v0.30.0"
export KUBECTL_VERSION="v1.33.4"
export HELM_VERSION="v3.19.0"
export KIND_NODE_IMAGE="kindest/node:v1.33.4@sha256:25a6018e48dfcaee478f4a59af81157a437f15e6e140bf103f85a2e7cd0cbbf2"
export CLUSTER_NAME="${CLUSTER_NAME:-kind}"
