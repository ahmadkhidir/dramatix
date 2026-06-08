variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "lambda_runtime" {
  description = "Lambda runtime identifier (e.g., python3.12)"
  type        = string
}

variable "aws_region" {
  description = "AWS region for service endpoints"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for Lambda VPC attachment"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for Lambda VPC attachment"
  type        = list(string)
}

variable "db_endpoint" {
  description = "RDS instance endpoint (host:port)"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "db_username" {
  description = "Database master username"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Database master password"
  type        = string
  sensitive   = true
}

variable "redis_endpoint" {
  description = "ElastiCache Redis endpoint"
  type        = string
}

variable "sqs_queue_arn" {
  description = "SQS generation queue ARN"
  type        = string
}

variable "sqs_queue_url" {
  description = "SQS generation queue URL"
  type        = string
}

variable "firebase_project_id" {
  description = "Firebase project ID (for env var injection into Lambda)"
  type        = string
}

variable "firebase_secret_arn" {
  description = "ARN of the Secrets Manager secret holding Firebase credentials"
  type        = string
}
