# =============================================================================
# IAM Roles & Policies
# =============================================================================
# Defines IAM roles for:
# 1. EKS Pod Identity — IRSA role for model-serving pods to pull from ECR
# 2. CI/CD Pipeline   — Role for automated deployments
# 3. CloudWatch       — Logging and monitoring permissions
#
# All roles follow the principle of least privilege.
# =============================================================================

# -----------------------------------------------------------------------------
# IRSA: Model Serving Pod Role
# -----------------------------------------------------------------------------
# This role is assumed by the model-serving pods via IRSA (IAM Roles for
# Service Accounts). It grants:
# - ECR image pull permissions
# - CloudWatch Logs write permissions
# - S3 read access for model artifacts (if models are stored in S3)

module "model_serving_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.34"

  role_name = "${var.project_name}-model-serving-role"

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["ml-serving:model-serving-sa"]
    }
  }

  tags = {
    Environment = var.environment
    Component   = "model-serving"
  }
}

# Custom policy: ECR pull + CloudWatch Logs + S3 model artifacts
resource "aws_iam_role_policy" "model_serving_policy" {
  name = "${var.project_name}-model-serving-policy"
  role = module.model_serving_irsa.iam_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRPull"
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetAuthorizationToken"
        ]
        Resource = "*"
      },
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Resource = "arn:aws:logs:${var.aws_region}:*:log-group:/ml-serving/*"
      },
      {
        Sid    = "S3ModelArtifacts"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Resource = [
          "arn:aws:s3:::${var.project_name}-models-*",
          "arn:aws:s3:::${var.project_name}-models-*/*"
        ]
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# CI/CD Deployment Role
# -----------------------------------------------------------------------------
# Role assumed by CI/CD pipelines (GitHub Actions, Jenkins, etc.) to:
# - Push images to ECR
# - Update EKS deployments
# - Manage Kubernetes resources

resource "aws_iam_role" "cicd_deployment" {
  name = "${var.project_name}-cicd-deployment-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Replace with your CI/CD provider's OIDC ARN
          AWS = "arn:aws:iam::root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = var.aws_region
          }
        }
      }
    ]
  })

  tags = {
    Environment = var.environment
    Component   = "cicd"
  }
}

resource "aws_iam_role_policy" "cicd_policy" {
  name = "${var.project_name}-cicd-policy"
  role = aws_iam_role.cicd_deployment.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRFullAccess"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = "*"
      },
      {
        Sid    = "EKSAccess"
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster",
          "eks:ListClusters"
        ]
        Resource = module.eks.cluster_arn
      }
    ]
  })
}
