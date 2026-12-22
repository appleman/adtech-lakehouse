#!/usr/bin/env bash
# Removes everything the installer created. DESTRUCTIVE: deletes PVCs (all lakehouse data).
# Usage: scripts/uninstall.sh --yes
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
[ "${1:-}" = "--yes" ] || { echo "This deletes ALL lakehouse data on context $(kubectl config current-context). Re-run with --yes."; exit 1; }

helm -n warehouse uninstall trino 2>/dev/null
helm -n storage uninstall lakekeeper 2>/dev/null
kubectl delete -k gitops/apps/postgres-source --ignore-not-found
kubectl -n source delete job,cm --all --ignore-not-found
kubectl delete -k gitops/apps/lakekeeper --ignore-not-found
kubectl -n storage delete job lakekeeper-bootstrap --ignore-not-found
kubectl delete -k gitops/apps/minio --ignore-not-found
for ns in source storage warehouse; do kubectl -n "$ns" delete pvc --all --ignore-not-found; done
echo "Done. Namespaces were kept (kubectl delete -k gitops/base/namespaces to remove them)."
