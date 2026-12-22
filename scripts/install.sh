#!/usr/bin/env bash
# AdTech Lakehouse installer (idempotent). Targets the CURRENT kubectl context.
# Usage: scripts/install.sh [all|phase1|phase2|phase3]   (default: all)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

LAKEKEEPER_CHART_VERSION="0.15.0"
TRINO_CHART_VERSION="1.45.0"

log() { printf '\n==> %s\n' "$*"; }

preflight() {
  command -v kubectl >/dev/null || { echo "kubectl not found"; exit 1; }
  command -v helm >/dev/null || { echo "helm not found"; exit 1; }
  log "Context: $(kubectl config current-context)"
  kubectl get nodes --no-headers | awk '$2!="Ready"{bad=1} END{exit bad}' \
    || { echo "Not all nodes are Ready"; exit 1; }
}

phase1() {
  log "Phase 1: namespaces"
  kubectl apply -k gitops/base/namespaces
}

phase2() {
  log "Phase 2: MinIO"
  kubectl apply -k gitops/apps/minio
  kubectl -n storage rollout status sts/minio --timeout=300s
  kubectl -n storage wait --for=condition=complete job/minio-make-bucket --timeout=300s

  log "Phase 2: Lakekeeper (Postgres + chart ${LAKEKEEPER_CHART_VERSION})"
  kubectl apply -k gitops/apps/lakekeeper
  kubectl -n storage rollout status sts/lakekeeper-db --timeout=300s
  helm repo add lakekeeper https://lakekeeper.github.io/lakekeeper-charts/ >/dev/null 2>&1 || true
  helm repo update lakekeeper >/dev/null
  # No --wait: Helm's wait deadlocks with the pre-install DB migration job.
  helm upgrade --install lakekeeper lakekeeper/lakekeeper \
    --version "$LAKEKEEPER_CHART_VERSION" -n storage -f gitops/apps/lakekeeper/values.yaml
  kubectl -n storage rollout status deploy/lakekeeper --timeout=300s
  # Bootstrap + create the 'lakehouse' warehouse (safe to re-run)
  kubectl -n storage delete job lakekeeper-bootstrap --ignore-not-found
  kubectl apply -f gitops/apps/lakekeeper/bootstrap-job.yaml
  kubectl -n storage wait --for=condition=complete job/lakekeeper-bootstrap --timeout=180s

  log "Phase 2: Trino (chart ${TRINO_CHART_VERSION})"
  helm repo add trino https://trinodb.github.io/charts >/dev/null 2>&1 || true
  helm repo update trino >/dev/null
  helm upgrade --install trino trino/trino \
    --version "$TRINO_CHART_VERSION" -n warehouse -f gitops/apps/trino/values.yaml
  kubectl -n warehouse rollout status deploy/trino-coordinator --timeout=420s
  kubectl -n warehouse rollout status deploy/trino-worker --timeout=420s
}

phase3() {
  log "Phase 3: source Postgres"
  kubectl apply -k gitops/apps/postgres-source
  kubectl -n source rollout status sts/postgres --timeout=300s

  log "Phase 3: CDC generator (seed once)"
  kubectl -n source create configmap cdc-generator-code \
    --from-file=src/cdc-generator/generator.py --dry-run=client -o yaml | kubectl apply -f -
  # Seed is a no-op if data already exists ("already seeded").
  kubectl -n source delete job cdc-generator-seed --ignore-not-found
  kubectl apply -f gitops/apps/postgres-source/generator-job.yaml
  kubectl -n source wait --for=condition=complete job/cdc-generator-seed --timeout=300s
}

main() {
  local target="${1:-all}"
  preflight
  case "$target" in
    phase1) phase1 ;;
    phase2) phase1; phase2 ;;
    phase3) phase1; phase3 ;;
    all)    phase1; phase2; phase3 ;;
    *) echo "usage: $0 [all|phase1|phase2|phase3]"; exit 1 ;;
  esac
  log "Install finished. Run: make validate"
}
main "$@"
