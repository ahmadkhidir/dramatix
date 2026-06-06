# VPC Module — Networking foundation for Dramatix.
#
# Creates a VPC with:
#   - Public subnets for load balancers and NAT gateway
#   - Private subnets for Lambda, RDS, ElastiCache
#   - Internet Gateway + NAT Gateway for outbound access
#   - VPC endpoints for AWS services (S3, Secrets Manager, etc.)

# Placeholder — full implementation in Slice 1.1 infra workstream.
# This module is scaffolded for CI validation.

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "${var.project_name}-${var.environment}"
    Environment = var.environment
  }
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "private_subnet_ids" {
  value = []
}

output "public_subnet_ids" {
  value = []
}
