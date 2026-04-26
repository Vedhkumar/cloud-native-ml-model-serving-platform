#!/usr/bin/env bash
# =============================================================================
# setup-cluster.sh — Initial Cluster Setup
# =============================================================================
# Usage: ./scripts/setup-cluster.sh
#
# Run this after `terraform apply` to:
# 1. Configure kubectl
# 2. Install metrics-server (required for HPA)
# 3. Apply all Kubernetes manifests
# 4. Verify the deployment
# =============================================================================

set -euo pipefail

AWS_REGION="${1:-us-east-1}"
CLUSTER_NAME="${2:-ml-serving-platform-cluster}"

# ---- Colors ----
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $1"; }
ok()   { echo -e "${GREEN}[✓]${NC} $1"; }

echo -e "\n${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   ML Serving Platform — Cluster Setup                    ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}\n"

# ---- Step 1: Configure kubectl ----
echo -e "${YELLOW}━━━ Step 1/4: Configuring kubectl ━━━${NC}"
log "Updating kubeconfig for cluster: ${CLUSTER_NAME}..."
aws eks update-kubeconfig \
  --region "${AWS_REGION}" \
  --name "${CLUSTER_NAME}"
ok "kubectl configured"

# Verify cluster connectivity
log "Verifying cluster connectivity..."
kubectl cluster-info
ok "Cluster is reachable"

# ---- Step 2: Install Metrics Server ----
echo -e "\n${YELLOW}━━━ Step 2/4: Installing Metrics Server ━━━${NC}"
log "Deploying metrics-server (required for HPA)..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
ok "metrics-server deployed"

# Wait for metrics-server to be ready
log "Waiting for metrics-server to be ready..."
kubectl wait --for=condition=available deployment/metrics-server \
  -n kube-system \
  --timeout=120s
ok "metrics-server is ready"

# ---- Step 3: Apply Kubernetes Manifests ----
echo -e "\n${YELLOW}━━━ Step 3/4: Applying Kubernetes Manifests ━━━${NC}"

log "Creating namespace..."
kubectl apply -f kubernetes/namespace.yaml
ok "Namespace created"

log "Creating service account..."
kubectl apply -f kubernetes/serviceaccount.yaml
ok "Service account created"

log "Creating ConfigMap..."
kubectl apply -f kubernetes/configmap.yaml
ok "ConfigMap created"

log "Creating network policy..."
kubectl apply -f kubernetes/networkpolicy.yaml
ok "Network policy created"

log "Creating deployment..."
kubectl apply -f kubernetes/deployment.yaml
ok "Deployment created"

log "Creating service..."
kubectl apply -f kubernetes/service.yaml
ok "Service created"

log "Creating HPA..."
kubectl apply -f kubernetes/hpa.yaml
ok "HPA created"

log "Creating PDB..."
kubectl apply -f kubernetes/pdb.yaml
ok "PDB created"

log "Creating ingress..."
kubectl apply -f kubernetes/ingress.yaml
ok "Ingress created"

# ---- Step 4: Verify ----
echo -e "\n${YELLOW}━━━ Step 4/4: Verification ━━━${NC}"

log "Waiting for deployment rollout..."
kubectl rollout status deployment/model-serving -n ml-serving --timeout=300s
ok "Deployment is ready"

echo ""
log "Deployment:"
kubectl get deployment -n ml-serving
echo ""
log "Pods:"
kubectl get pods -n ml-serving -o wide
echo ""
log "Services:"
kubectl get svc -n ml-serving
echo ""
log "HPA:"
kubectl get hpa -n ml-serving
echo ""
log "PDB:"
kubectl get pdb -n ml-serving

echo -e "\n${GREEN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   Cluster setup complete!                                ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════╝${NC}\n"
