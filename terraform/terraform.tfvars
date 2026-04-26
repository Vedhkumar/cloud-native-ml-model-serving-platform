# =============================================================================
# Default Variable Values
# =============================================================================
# Override these values per environment. This file represents a development
# configuration with cost-optimised settings.
# =============================================================================

# General
project_name = "ml-serving-platform"
environment  = "dev"
aws_region   = "us-east-1"

# VPC & Networking
vpc_cidr           = "10.0.0.0/16"
availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]

private_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
public_subnet_cidrs  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

# EKS
cluster_version     = "1.29"
node_instance_types = ["t3.medium"]
node_desired_size   = 2
node_min_size       = 1
node_max_size       = 5
node_disk_size      = 50

# ECR
ecr_repository_names = [
  "ml-model-server",
  "ml-model-v1",
  "ml-model-v2"
]
ecr_image_retention_count = 10

# HPA / Scaling
model_replicas_min = 2
model_replicas_max = 10
hpa_cpu_target     = 60
