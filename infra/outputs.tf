# Output values for Dramatix infrastructure.

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "db_endpoint" {
  description = "RDS instance endpoint (host:port)"
  value       = module.rds.endpoint
  sensitive   = true
}

output "redis_endpoint" {
  description = "ElastiCache Redis endpoint"
  value       = module.elasticache.endpoint
  sensitive   = true
}

output "lambda_api_function_arn" {
  description = "API Lambda function ARN"
  value       = module.lambda.api_function_arn
}

output "lambda_worker_function_arn" {
  description = "Worker Lambda function ARN"
  value       = module.lambda.worker_function_arn
}

output "sqs_generation_queue_url" {
  description = "SQS generation queue URL"
  value       = module.sqs.generation_queue_url
}

output "api_gateway_url" {
  description = "API Gateway invoke URL"
  value       = module.api_gateway.api_url
}

output "websocket_endpoint" {
  description = "WebSocket API Gateway endpoint"
  value       = module.api_gateway.websocket_api_endpoint
}
