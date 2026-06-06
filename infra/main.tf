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
