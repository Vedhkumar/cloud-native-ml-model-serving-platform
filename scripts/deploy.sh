#!/usr/bin/env bash
# =============================================================================
# deploy.sh — Build, Push, and Deploy ML Model to EKS
# =============================================================================
# Usage: ./scripts/deploy.sh [MODEL_VERSION] [AWS_REGION] [AWS_ACCOUNT_ID]
#
# This script automates the full deployment pipeline:
# 1. Authenticates with ECR
# 2. Builds the Docker image with the model baked in
# 3. Tags and pushes to ECR
# 4. Updates the Kubernetes deployment with the new image
# 5. Monitors the rollout status
# =============================================================================

set -euo pipefail

# ---- Configuration ----
MODEL_VERSION="${1:-v1}"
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
NC='\033[0m' # No Color

log()  { echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $1"; }
ok()   { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
err()  { echo -e "${RED}[✗]${NC} $1"; exit 1; }

# =============================================================================
echo -e "\n${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   ML Model Serving Platform — Deployment Pipeline       ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}\n"

log "Model Version : ${MODEL_VERSION}"
log "AWS Region    : ${AWS_REGION}"
log "AWS Account   : ${AWS_ACCOUNT_ID}"
log "ECR Repo      : ${ECR_REPO}"
log "K8s Namespace : ${NAMESPACE}"

# ---- Step 1: ECR Authentication ----
echo -e "\n${YELLOW}━━━ Step 1/5: ECR Authentication ━━━${NC}"
log "Authenticating Docker with ECR..."
aws ecr get-login-password --region "${AWS_REGION}" | \
  docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
ok "ECR authentication successful"

# ---- Step 2: Build Docker Image ----
echo -e "\n${YELLOW}━━━ Step 2/5: Building Docker Image ━━━${NC}"
log "Building image: ${ECR_REPO}:${MODEL_VERSION}"
docker build \
  --build-arg MODEL_VERSION="${MODEL_VERSION}" \
  --tag "${ECR_REPO}:${MODEL_VERSION}" \
  --tag "${ECR_REPO}:latest" \
  --file Dockerfile \
  .
ok "Docker image built successfully"

# ---- Step 3: Push to ECR ----
echo -e "\n${YELLOW}━━━ Step 3/5: Pushing to ECR ━━━${NC}"
log "Pushing ${ECR_REPO}:${MODEL_VERSION}..."
docker push "${ECR_REPO}:${MODEL_VERSION}"
docker push "${ECR_REPO}:latest"
ok "Image pushed to ECR"

# ---- Step 4: Update Kubernetes Deployment ----
echo -e "\n${YELLOW}━━━ Step 4/5: Updating Kubernetes Deployment ━━━${NC}"

# Update the ConfigMap with the new model version
log "Updating ConfigMap with MODEL_VERSION=${MODEL_VERSION}..."
kubectl set data configmap/model-serving-config \
  --namespace "${NAMESPACE}" \
  MODEL_VERSION="${MODEL_VERSION}" \
  2>/dev/null || warn "ConfigMap update skipped (may not exist yet)"

# Update the deployment image
log "Setting deployment image to ${ECR_REPO}:${MODEL_VERSION}..."
kubectl set image deployment/${DEPLOYMENT_NAME} \
  model-server="${ECR_REPO}:${MODEL_VERSION}" \
  --namespace "${NAMESPACE}" \
  --record
ok "Deployment image updated"

# ---- Step 5: Monitor Rollout ----
echo -e "\n${YELLOW}━━━ Step 5/5: Monitoring Rollout ━━━${NC}"
log "Waiting for rollout to complete..."

if kubectl rollout status deployment/${DEPLOYMENT_NAME} \
  --namespace "${NAMESPACE}" \
  --timeout=300s; then
  ok "Rollout completed successfully!"
else
  err "Rollout failed! Run: kubectl rollout undo deployment/${DEPLOYMENT_NAME} -n ${NAMESPACE}"
fi

# ---- Summary ----
echo -e "\n${GREEN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   Deployment Complete!                                   ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════╝${NC}\n"

log "Deployment Details:"
kubectl get deployment ${DEPLOYMENT_NAME} -n ${NAMESPACE} -o wide
echo ""
log "Pod Status:"
kubectl get pods -n ${NAMESPACE} -l app.kubernetes.io/name=model-serving
echo ""
log "Service Endpoint:"
kubectl get svc model-serving -n ${NAMESPACE} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "Pending..."
echo ""
