#!/usr/bin/env bash
# =============================================================================
# rollback.sh — Rollback ML Model Deployment
# =============================================================================
# Usage: ./scripts/rollback.sh [REVISION_NUMBER]
#
# Rolls back the model-serving deployment to:
# - The previous revision (default)
# - A specific revision number (if provided)
# =============================================================================

set -euo pipefail

NAMESPACE="ml-serving"
DEPLOYMENT_NAME="model-serving"
REVISION="${1:-}"

# ---- Colors ----
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $1"; }
ok()   { echo -e "${GREEN}[✓]${NC} $1"; }
err()  { echo -e "${RED}[✗]${NC} $1"; exit 1; }

echo -e "\n${YELLOW}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${YELLOW}║   ML Model Serving Platform — Rollback                   ║${NC}"
echo -e "${YELLOW}╚══════════════════════════════════════════════════════════╝${NC}\n"

# ---- Show Current State ----
log "Current deployment status:"
kubectl get deployment ${DEPLOYMENT_NAME} -n ${NAMESPACE} -o wide
echo ""

log "Rollout history:"
kubectl rollout history deployment/${DEPLOYMENT_NAME} -n ${NAMESPACE}
echo ""

# ---- Perform Rollback ----
if [ -n "${REVISION}" ]; then
  log "Rolling back to revision ${REVISION}..."
  kubectl rollout undo deployment/${DEPLOYMENT_NAME} \
    --namespace "${NAMESPACE}" \
    --to-revision="${REVISION}"
else
  log "Rolling back to previous revision..."
  kubectl rollout undo deployment/${DEPLOYMENT_NAME} \
    --namespace "${NAMESPACE}"
fi

# ---- Monitor Rollback ----
log "Waiting for rollback to complete..."
if kubectl rollout status deployment/${DEPLOYMENT_NAME} \
  --namespace "${NAMESPACE}" \
  --timeout=300s; then
  ok "Rollback completed successfully!"
else
  err "Rollback failed! Manual intervention required."
fi

# ---- Post-Rollback Status ----
echo ""
log "Post-rollback deployment status:"
kubectl get deployment ${DEPLOYMENT_NAME} -n ${NAMESPACE} -o wide
echo ""
log "Pod status:"
kubectl get pods -n ${NAMESPACE} -l app.kubernetes.io/name=model-serving
