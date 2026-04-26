# =============================================================================
# Amazon ECR Repositories
# =============================================================================
# Creates private ECR repositories for storing ML model container images.
# Each repository supports:
# - Image scanning on push (vulnerability detection)
# - Image tag immutability (prevents overwriting published tags)
# - Lifecycle policies (auto-cleanup of old/untagged images)
#
# The repositories are designed for a multi-model architecture:
# - ml-model-server : The base inference server image
# - ml-model-v1     : Model version 1 container
# - ml-model-v2     : Model version 2 container (for canary/blue-green swaps)
# =============================================================================

resource "aws_ecr_repository" "model_repos" {
  for_each = toset(var.ecr_repository_names)

  name                 = "${var.project_name}/${each.value}"
  image_tag_mutability = "IMMUTABLE" # Prevents tag overwriting for traceability

  # Scan images on push for CVEs and vulnerabilities
  image_scanning_configuration {
    scan_on_push = true
  }

  # Encryption at rest using AWS-managed KMS key
  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = "${var.project_name}-${each.value}"
    Environment = var.environment
    Component   = "model-registry"
  }
}

# =============================================================================
# ECR Lifecycle Policies
# =============================================================================
# Automatically expire old untagged images to control storage costs.
# Retains the most recent N tagged images as configured.

resource "aws_ecr_lifecycle_policy" "model_repos" {
  for_each   = aws_ecr_repository.model_repos
  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images older than 14 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 14
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep only the last ${var.ecr_image_retention_count} tagged images"
        selection = {
          tagStatus   = "tagged"
          tagPrefixList = ["v"]
          countType   = "imageCountMoreThan"
          countNumber = var.ecr_image_retention_count
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# =============================================================================
# ECR Pull-Through Cache (Optional)
# =============================================================================
# Allows caching of public container images (e.g., Python base images)
# to reduce pull latency and avoid Docker Hub rate limits.

# resource "aws_ecr_pull_through_cache_rule" "docker_hub" {
#   ecr_repository_prefix = "docker-hub"
#   upstream_registry_url = "registry-1.docker.io"
# }
