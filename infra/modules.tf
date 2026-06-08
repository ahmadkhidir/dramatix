/** VPC module for Dramatix networking.

Creates a VPC with public and private subnets, NAT gateway,
internet gateway, and necessary route tables.
*/

module "vpc" {
  source = "./modules/vpc"

  environment          = var.environment
  project_name         = var.project_name
  aws_region           = var.aws_region
  vpc_cidr             = var.vpc_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
  public_subnet_cidrs  = var.public_subnet_cidrs
  availability_zones   = data.aws_availability_zones.available.names
}

/** RDS module for PostgreSQL database.

Creates a PostgreSQL RDS instance (or Aurora Serverless v2 in production)
within the private subnets with appropriate security groups.
*/

module "rds" {
  source = "./modules/rds"

  environment        = var.environment
  project_name       = var.project_name
  vpc_id             = module.vpc.vpc_id
  vpc_cidr           = module.vpc.vpc_cidr_block
  private_subnet_ids = module.vpc.private_subnet_ids
  db_instance_class  = var.db_instance_class
  db_name            = var.db_name
  db_username        = var.db_username
  db_password        = var.db_password
}

/** ElastiCache module for Redis caching.

Provides Redis cluster for continuity state, prompt templates,
and session data during active generation.
*/

module "elasticache" {
  source = "./modules/elasticache"

  environment        = var.environment
  project_name       = var.project_name
  vpc_id             = module.vpc.vpc_id
  vpc_cidr           = module.vpc.vpc_cidr_block
  private_subnet_ids = module.vpc.private_subnet_ids
  node_type          = var.redis_node_type
}

/** SQS module for generation job queue.

Creates a standard SQS queue with a dead-letter queue
for failed generation jobs.
*/

module "sqs" {
  source = "./modules/sqs"

  environment  = var.environment
  project_name = var.project_name
}

/** Lambda module for API and worker functions.

Creates Lambda functions with appropriate IAM roles,
VPC attachment (for database access), and environment variables.
*/

module "lambda" {
  source = "./modules/lambda"

  environment         = var.environment
  project_name        = var.project_name
  lambda_runtime      = var.lambda_runtime
  aws_region          = var.aws_region
  vpc_id              = module.vpc.vpc_id
  private_subnet_ids  = module.vpc.private_subnet_ids
  db_endpoint         = module.rds.endpoint
  db_name             = var.db_name
  db_username         = var.db_username
  db_password         = var.db_password
  redis_endpoint      = module.elasticache.endpoint
  sqs_queue_arn       = module.sqs.generation_queue_arn
  sqs_queue_url       = module.sqs.generation_queue_url
  firebase_project_id = var.firebase_project_id
  firebase_secret_arn = aws_secretsmanager_secret.firebase_credentials.arn
}

/** API Gateway module for HTTP API and WebSocket API.

Proxies requests to the API Lambda and manages WebSocket
connections for generation progress streaming.
*/

module "api_gateway" {
  source = "./modules/api_gateway"

  environment              = var.environment
  project_name             = var.project_name
  firebase_project_id      = var.firebase_project_id
  lambda_api_function_arn  = module.lambda.api_function_arn
  lambda_api_function_name = module.lambda.api_function_name
}
