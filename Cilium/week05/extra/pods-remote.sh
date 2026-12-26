#!/usr/bin/env bash
# LAB-05-E10, E11 준비(쓰기): pod-a 는 kind-worker, pod-c 는 kind-worker2 에 만든다. 정리는 common/kind/down.sh 가 클러스터와 함께 한다.
source "$(dirname "$0")/lib.sh"
source "$(dirname "$0")/remote.sh"
record "$0" "$@"
require_context
kubectl apply -f "$M/pods-remote.yaml"
require_remote_pods
kubectl get pod pod-a pod-c -o wide
# 예상(미실행): 둘 다 1/1 Running, pod-a의 NODE는 kind-worker, pod-c의 NODE는 kind-worker2
