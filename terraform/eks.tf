# =============================================================================
# Amazon EKS Cluster
# =============================================================================
# Provisions the EKS control plane and managed node group using the official
# terraform-aws-modules/eks module. Key design decisions:
#
# 1. Control plane runs in BOTH public and private subnets for API access.
# 2. Worker nodes run exclusively in PRIVATE subnets — no public IPs.
# 3. Managed node groups handle AMI updates, draining, and lifecycle.
# 4. IRSA (IAM Roles for Service Accounts) is enabled for fine-grained
#    pod-level IAM permissions.
# 5. CoreDNS, kube-proxy, and vpc-cni add-ons are cluster-managed.
# =============================================================================

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.8"

  # ---------- Cluster Identity ----------
  cluster_name    = "${var.project_name}-cluster"
  cluster_version = var.cluster_version

  # ---------- Networking ----------
  # The control plane ENIs are placed in private subnets.
  # Public endpoint is enabled for kubectl access from CI/CD and developer machines.
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  cluster_endpoint_public_access  = true
  cluster_endpoint_private_access = true

  # ---------- Cluster Add-ons ----------
  # These are EKS-managed add-ons that are automatically updated.
  cluster_addons = {
    coredns = {
      most_recent = true
    }
    kube-proxy = {
      most_recent = true
    }
    vpc-cni = {
      most_recent = true
    }
    aws-ebs-csi-driver = {
      most_recent              = true
      service_account_role_arn = module.ebs_csi_irsa.iam_role_arn
    }
  }

  # ---------- Managed Node Groups ----------
  # A single node group for the ML inference workloads.
  # Nodes are launched in private subnets with no public IP exposure.
  eks_managed_node_groups = {
    ml_inference = {
      name = "${var.project_name}-inference-nodes"

      instance_types = var.node_instance_types
      capacity_type  = "ON_DEMAND" # Use ON_DEMAND for inference reliability

      min_size     = var.node_min_size
      max_size     = var.node_max_size
      desired_size = var.node_desired_size
      disk_size    = var.node_disk_size

      # Node labels for pod scheduling affinity
      labels = {
        role        = "ml-inference"
        environment = var.environment
      }

      # Taints can be added to dedicate nodes to ML workloads only
      # taints = [{
      #   key    = "dedicated"
      #   value  = "ml-inference"
      #   effect = "NO_SCHEDULE"
      # }]

      tags = {
        Name        = "${var.project_name}-inference-node"
        Environment = var.environment
      }
    }
  }

  # ---------- Access Configuration ----------
  # Enable access entries for IAM-based cluster authentication
  enable_cluster_creator_admin_permissions = true

  tags = {
    Name        = "${var.project_name}-cluster"
    Environment = var.environment
  }
}

# =============================================================================
# IRSA: EBS CSI Driver
# =============================================================================
# IAM Role for Service Account — allows the EBS CSI driver to manage volumes.
module "ebs_csi_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.34"

  role_name             = "${var.project_name}-ebs-csi-driver"
  attach_ebs_csi_policy = true

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }

  tags = {
    Environment = var.environment
  }
}
