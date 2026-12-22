#!/usr/bin/env bash
set -euo pipefail
fail=0
echo "[1] nodes Ready"
not_ready=$(kubectl get nodes --no-headers | awk '$2!="Ready"' | wc -l)
[ "$not_ready" -eq 0 ] || { echo "FAIL: $not_ready node(s) not Ready"; fail=1; }
echo "[2] storage class for workloads"
kubectl get sc openebs-hostpath >/dev/null || { echo "FAIL: openebs-hostpath missing"; fail=1; }
echo "[3] namespaces"
for n in source storage warehouse orchestration semantic bi; do
  kubectl get ns "$n" >/dev/null 2>&1 || { echo "FAIL: ns $n missing"; fail=1; }
done
[ $fail -eq 0 ] && echo "GATE 1 PASSED" || exit 1
