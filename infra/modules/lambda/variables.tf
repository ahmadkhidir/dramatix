variable "environment" { type = string }
variable "project_name" { type = string }
variable "lambda_runtime" { type = string }
variable "vpc_id" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "db_endpoint" { type = string }
variable "db_name" { type = string }
variable "db_username" { type = string }
variable "db_password" { type = string; sensitive = true }
variable "redis_endpoint" { type = string }
variable "sqs_queue_arn" { type = string }
variable "sqs_queue_url" { type = string }
