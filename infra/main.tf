# Terraform configuration for Dramatix AWS infrastructure.
#
# Uses S3 backend + DynamoDB lock for state management.
# Modular design with separate state per environment.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.70.0, < 6.0.0"
    }
  }

  # Backend is configured per environment via -backend-config flag
  # Example: terraform init -backend-config=environments/dev/backend.tfvars
  backend "s3" {}
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "dramatix"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# Data sources for availability zones in the region
data "aws_availability_zones" "available" {
  state = "available"
}

# ── AWS Secrets Manager: Firebase Service Account Credentials ─────────────────
# Stores the Firebase Admin SDK service account JSON.
# The actual secret value must be set manually or via CI after initial creation.
# Lambda reads this secret at cold start to initialize the Firebase Admin SDK.

resource "aws_secretsmanager_secret" "firebase_credentials" {
  name        = "${var.project_name}-${var.environment}-firebase-credentials"
  description = "Firebase Admin SDK service account JSON for ${var.environment}"

  tags = {
    Name        = "${var.project_name}-${var.environment}-firebase-credentials"
    Environment = var.environment
  }
}

# Placeholder secret value — MUST be overwritten with the actual Firebase
# service account JSON before first deploy. CI pipeline should update this.
resource "aws_secretsmanager_secret_version" "firebase_credentials" {
  secret_id     = aws_secretsmanager_secret.firebase_credentials.id
  secret_string = jsonencode({ placeholder = "Replace with Firebase service account JSON" })
}
