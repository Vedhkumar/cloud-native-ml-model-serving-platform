#!/usr/bin/env bash
# =============================================================================
# destroy.sh — Tear Down All Infrastructure
# =============================================================================
# Usage: ./scripts/destroy.sh
#
# Safely destroys all resources in reverse order:
# 1. Kubernetes resources
# 2. Docker images from ECR
# 3. Terraform-managed infrastructure
# =============================================================================

set -euo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log()  { echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }

echo -e "\n${RED}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${RED}║   WARNING: Infrastructure Destruction                    ║${NC}"
echo -e "${RED}╚══════════════════════════════════════════════════════════╝${NC}\n"

read -p "Are you sure you want to destroy ALL resources? (yes/no): " CONFIRM
if [ "${CONFIRM}" != "yes" ]; then
  echo "Aborted."
  exit 0
fi

# ---- Step 1: Delete Kubernetes Resources ----
log "Deleting Kubernetes resources..."
kubectl delete -f kubernetes/ --ignore-not-found=true 2>/dev/null || \
  warn "Kubernetes resources already deleted or cluster unreachable"

# ---- Step 2: Terraform Destroy ----
log "Destroying Terraform infrastructure..."
cd terraform
terraform destroy -auto-approve
cd ..

log "Infrastructure destroyed."
