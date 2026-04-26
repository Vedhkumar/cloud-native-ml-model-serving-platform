#!/usr/bin/env bash
# =============================================================================
# model-swap.sh — Swap Model Version Without Downtime
# =============================================================================
# Usage: ./scripts/model-swap.sh <NEW_VERSION> [AWS_REGION] [AWS_ACCOUNT_ID]
#
# Performs a zero-downtime model version swap:
# 1. Updates the ConfigMap with the new model version
# 2. Updates the Deployment image tag
# 3. Uses the rolling update strategy (maxSurge: 1, maxUnavailable: 0)
# 4. Verifies the new version is serving via the /model/info endpoint
# =============================================================================

set -euo pipefail

# ---- Arguments ----
NEW_VERSION="${1:?Usage: model-swap.sh <NEW_VERSION> [AWS_REGION] [AWS_ACCOUNT_ID]}"
AWS_REGION="${2:-us-east-1}"
AWS_ACCOUNT_ID="${3:-$(aws sts get-caller-identity --query Account --output text)}"
PROJECT_NAME="ml-serving-platform"
ECR_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}/ml-model-server"
NAMESPACE="ml-serving"
DEPLOYMENT_NAME="model-serving"

# ---- Colors ----
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $1"; }
ok()   { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
err()  { echo -e "${RED}[✗]${NC} $1"; exit 1; }

echo -e "\n${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   ML Model Version Swap — Zero Downtime                  ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}\n"

# ---- Get Current Version ----
CURRENT_VERSION=$(kubectl get configmap model-serving-config \
  -n ${NAMESPACE} \
  -o jsonpath='{.data.MODEL_VERSION}' 2>/dev/null || echo "unknown")

log "Current Version : ${CURRENT_VERSION}"
log "Target Version  : ${NEW_VERSION}"
log "ECR Image       : ${ECR_REPO}:${NEW_VERSION}"

if [ "${CURRENT_VERSION}" = "${NEW_VERSION}" ]; then
  warn "Already running version ${NEW_VERSION}. Nothing to do."
  exit 0
fi

# ---- Step 1: Verify Image Exists in ECR ----
echo -e "\n${YELLOW}━━━ Step 1/4: Verifying Image in ECR ━━━${NC}"
if aws ecr describe-images \
  --repository-name "${PROJECT_NAME}/ml-model-server" \
  --image-ids imageTag="${NEW_VERSION}" \
  --region "${AWS_REGION}" > /dev/null 2>&1; then
  ok "Image ${NEW_VERSION} found in ECR"
else
  err "Image ${NEW_VERSION} not found in ECR. Build and push first."
fi

# ---- Step 2: Update ConfigMap ----
echo -e "\n${YELLOW}━━━ Step 2/4: Updating ConfigMap ━━━${NC}"
kubectl patch configmap model-serving-config \
  -n ${NAMESPACE} \
  --type merge \
  -p "{\"data\":{\"MODEL_VERSION\":\"${NEW_VERSION}\"}}"
ok "ConfigMap updated: MODEL_VERSION=${NEW_VERSION}"

# ---- Step 3: Update Deployment Image ----
echo -e "\n${YELLOW}━━━ Step 3/4: Rolling Update ━━━${NC}"
log "Updating deployment image..."
kubectl set image deployment/${DEPLOYMENT_NAME} \
  model-server="${ECR_REPO}:${NEW_VERSION}" \
  --namespace "${NAMESPACE}" \
  --record

# ---- Step 4: Monitor Rollout ----
echo -e "\n${YELLOW}━━━ Step 4/4: Monitoring Rollout ━━━${NC}"
if kubectl rollout status deployment/${DEPLOYMENT_NAME} \
  --namespace "${NAMESPACE}" \
  --timeout=300s; then
  ok "Model swap completed: ${CURRENT_VERSION} → ${NEW_VERSION}"
else
  warn "Rollout timed out. Initiating automatic rollback..."
  kubectl rollout undo deployment/${DEPLOYMENT_NAME} --namespace "${NAMESPACE}"

  kubectl patch configmap model-serving-config \
    -n ${NAMESPACE} \
    --type merge \
    -p "{\"data\":{\"MODEL_VERSION\":\"${CURRENT_VERSION}\"}}"

  err "Rollback complete. Reverted to ${CURRENT_VERSION}."
fi

# ---- Verification ----
echo -e "\n${GREEN}━━━ Verification ━━━${NC}"
log "Pods running version ${NEW_VERSION}:"
kubectl get pods -n ${NAMESPACE} \
  -l app.kubernetes.io/name=model-serving \
  -o custom-columns='NAME:.metadata.name,STATUS:.status.phase,READY:.status.containerStatuses[0].ready,IMAGE:.spec.containers[0].image'

# Verify via the /model/info endpoint
SERVICE_URL=$(kubectl get svc model-serving -n ${NAMESPACE} \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "")

if [ -n "${SERVICE_URL}" ]; then
  echo ""
  log "Checking model info endpoint..."
  curl -s "http://${SERVICE_URL}/model/info" | python3 -m json.tool 2>/dev/null || \
    warn "Could not reach service endpoint (DNS may still be propagating)"
fi

echo -e "\n${GREEN}Model swap complete!${NC}\n"
