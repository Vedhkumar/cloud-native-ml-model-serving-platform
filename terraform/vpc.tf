# =============================================================================
# VPC & Networking
# =============================================================================
# Provisions a production-grade VPC with:
# - Public subnets  → NAT Gateways, Load Balancers
# - Private subnets → EKS worker nodes (no direct internet exposure)
# - NAT Gateway     → Outbound internet for private subnets (ECR pulls, etc.)
# - Proper tagging  → Required for EKS service discovery of subnets
# =============================================================================

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.5"

  # ---------- Core VPC Settings ----------
  name = "${var.project_name}-vpc"
  cidr = var.vpc_cidr
  azs  = var.availability_zones

  # ---------- Subnet Configuration ----------
  # Private subnets host EKS worker nodes — isolated from direct internet access.
  # Public subnets host NAT Gateways and external-facing load balancers.
  private_subnets = var.private_subnet_cidrs
  public_subnets  = var.public_subnet_cidrs

  # ---------- NAT Gateway ----------
  # Single NAT Gateway for cost optimisation in dev/staging.
  # Set enable_nat_gateway = true and one_nat_gateway_per_az = true for prod HA.
  enable_nat_gateway   = true
  single_nat_gateway   = var.environment != "prod"
  one_nat_gateway_per_az = var.environment == "prod"

  # ---------- DNS ----------
  # Required for EKS and internal service discovery.
  enable_dns_hostnames = true
  enable_dns_support   = true

  # ---------- Subnet Tags ----------
  # These tags are REQUIRED for EKS to auto-discover subnets for:
  # - Internal load balancers (private subnets)
  # - External load balancers (public subnets)
  # - Karpenter / Cluster Autoscaler node placement
  public_subnet_tags = {
    "kubernetes.io/role/elb"                              = "1"
    "kubernetes.io/cluster/${var.project_name}-cluster"   = "shared"
  }

  private_subnet_tags = {
    "kubernetes.io/role/internal-elb"                     = "1"
    "kubernetes.io/cluster/${var.project_name}-cluster"   = "shared"
  }

  tags = {
    Name        = "${var.project_name}-vpc"
    Environment = var.environment
  }
}
