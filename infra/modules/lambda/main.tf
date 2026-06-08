# Lambda Module — Serverless compute for Dramatix.
#
# Creates Lambda functions for:
#   - API handler (FastAPI + Mangum) — HTTP API proxy
#   - Worker handler (SQS-triggered generation jobs)
#   - IAM roles with appropriate permissions for all services
#   - VPC attachment for database and cache access
#   - CloudWatch log groups with retention

# ── CloudWatch Log Groups ─────────────────────────────────────────────────────

resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/lambda/${var.project_name}-${var.environment}-api"
  retention_in_days = var.environment == "prod" ? 30 : 7

  tags = {
    Name        = "${var.project_name}-${var.environment}-api-logs"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_log_group" "worker" {
  name              = "/aws/lambda/${var.project_name}-${var.environment}-worker"
  retention_in_days = var.environment == "prod" ? 30 : 7

  tags = {
    Name        = "${var.project_name}-${var.environment}-worker-logs"
    Environment = var.environment
  }
}

# ── IAM Role ──────────────────────────────────────────────────────────────────

resource "aws_iam_role" "lambda_exec" {
  name = "${var.project_name}-${var.environment}-lambda-exec"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.project_name}-${var.environment}-lambda-role"
    Environment = var.environment
  }
}

# ── IAM Policy: CloudWatch Logs ───────────────────────────────────────────────

resource "aws_iam_role_policy" "cloudwatch_logs" {
  name = "${var.project_name}-${var.environment}-logs"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = [
          aws_cloudwatch_log_group.api.arn,
          "${aws_cloudwatch_log_group.api.arn}:*",
          aws_cloudwatch_log_group.worker.arn,
          "${aws_cloudwatch_log_group.worker.arn}:*",
        ]
      }
    ]
  })
}

# ── IAM Policy: VPC Network Interface (required for Lambda in VPC) ────────────

resource "aws_iam_role_policy" "vpc_access" {
  name = "${var.project_name}-${var.environment}-vpc"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses",
        ]
        Resource = "*"
      }
    ]
  })
}

# ── IAM Policy: SQS (generation queue + DLQ) ─────────────────────────────────

resource "aws_iam_role_policy" "sqs" {
  name = "${var.project_name}-${var.environment}-sqs"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes",
          "sqs:ChangeMessageVisibility",
        ]
        Resource = var.sqs_queue_arn
      },
      {
        Effect = "Allow"
        Action = [
          "sqs:SendMessage",
        ]
        Resource = var.sqs_queue_arn
      }
    ]
  })
}

# ── IAM Policy: S3 / R2 (object storage) ─────────────────────────────────────

resource "aws_iam_role_policy" "s3_access" {
  name = "${var.project_name}-${var.environment}-s3"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
        ]
        Resource = [
          "arn:aws:s3:::dramatix-*",
          "arn:aws:s3:::dramatix-*/*",
        ]
      }
    ]
  })
}

# ── IAM Policy: X-Ray tracing ────────────────────────────────────────────────

resource "aws_iam_role_policy" "xray" {
  name = "${var.project_name}-${var.environment}-xray"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "xray:PutTraceSegments",
          "xray:PutTelemetryRecords",
          "xray:GetSamplingRules",
          "xray:GetSamplingTargets",
        ]
        Resource = "*"
      }
    ]
  })
}

# ── IAM Policy: Secrets Manager (Firebase credentials) ─────────────────────────

resource "aws_iam_role_policy" "secrets_manager" {
  name = "${var.project_name}-${var.environment}-secrets"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
        ]
        Resource = var.firebase_secret_arn
      }
    ]
  })
}

# ── Security Group for Lambda ─────────────────────────────────────────────────

resource "aws_security_group" "lambda" {
  name        = "${var.project_name}-${var.environment}-lambda-sg"
  description = "Security group for Lambda functions — outbound only"
  vpc_id      = var.vpc_id

  # Lambda functions don't accept inbound connections directly.
  # All traffic is initiated by the Lambda, so we only need egress rules.
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-lambda-sg"
    Environment = var.environment
  }
}

# ── API Lambda Function ───────────────────────────────────────────────────────

resource "aws_lambda_function" "api" {
  function_name = "${var.project_name}-${var.environment}-api"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = var.lambda_runtime
  handler       = "app.main.handler"
  memory_size   = 512
  timeout       = 30

  # Deploy via CI/CD — placeholder package for initial scaffold.
  # CI pipeline will build + upload the real deployment artifact.
  filename         = "placeholder.zip"
  source_code_hash = filebase64sha256("placeholder.zip")

  # VPC attachment for RDS + ElastiCache access
  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      # Database
      DRAMATIX_DATABASE_URL      = "postgresql+asyncpg://${var.db_username}:${var.db_password}@${var.db_endpoint}/${var.db_name}"
      DRAMATIX_DATABASE_URL_SYNC = "postgresql://${var.db_username}:${var.db_password}@${var.db_endpoint}/${var.db_name}"

      # Cache
      DRAMATIX_REDIS_URL = "redis://${var.redis_endpoint}:6379/0"

      # Environment
      DRAMATIX_ENVIRONMENT = var.environment
      DRAMATIX_DEBUG       = var.environment != "prod" ? "true" : "false"

      # Firebase Auth
      DRAMATIX_FIREBASE_PROJECT_ID = var.firebase_project_id
      DRAMATIX_FIREBASE_SECRET_ARN = var.firebase_secret_arn
      # Disable mock auth in non-dev environments (backend reads the secret at init)
      DRAMATIX_MOCK_AUTH = var.environment == "dev" ? "true" : "false"

      # SQS (worker only; included on API for enqueue operations)
      DRAMATIX_SQS_GENERATION_QUEUE_URL = var.sqs_queue_url
      DRAMATIX_AWS_REGION               = var.aws_region
    }
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-api"
    Environment = var.environment
  }
}

# ── Worker Lambda Function ────────────────────────────────────────────────────

resource "aws_lambda_function" "worker" {
  function_name = "${var.project_name}-${var.environment}-worker"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = var.lambda_runtime
  handler       = "app.worker.handler.handle_sqs_event"
  memory_size   = 1024
  timeout       = 300 # 5 minutes — matches SQS visibility timeout

  # Deploy via CI/CD — placeholder package for initial scaffold
  filename         = "placeholder.zip"
  source_code_hash = filebase64sha256("placeholder.zip")

  # VPC attachment for RDS + ElastiCache access
  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      DRAMATIX_DATABASE_URL = "postgresql+asyncpg://${var.db_username}:${var.db_password}@${var.db_endpoint}/${var.db_name}"
      DRAMATIX_REDIS_URL    = "redis://${var.redis_endpoint}:6379/0"
      DRAMATIX_ENVIRONMENT  = var.environment
      DRAMATIX_DEBUG        = var.environment != "prod" ? "true" : "false"
      DRAMATIX_AWS_REGION   = var.aws_region

      # R2 / MinIO (in production, these point to Cloudflare R2)
      DRAMATIX_R2_BUCKET = "dramatix-${var.environment}"
    }
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-worker"
    Environment = var.environment
  }
}

# ── SQS Event Source Mapping (triggers worker on queue messages) ─────────────

resource "aws_lambda_event_source_mapping" "worker_sqs" {
  event_source_arn = var.sqs_queue_arn
  function_name    = aws_lambda_function.worker.arn

  batch_size = 1 # Process one generation job at a time
  enabled    = true
}

# ── Outputs ───────────────────────────────────────────────────────────────────

output "api_function_arn" {
  description = "API Lambda function ARN"
  value       = aws_lambda_function.api.arn
}

output "api_function_name" {
  description = "API Lambda function name"
  value       = aws_lambda_function.api.function_name
}

output "api_function_invoke_arn" {
  description = "API Lambda invoke ARN (for API Gateway permission)"
  value       = aws_lambda_function.api.invoke_arn
}

output "worker_function_arn" {
  description = "Worker Lambda function ARN"
  value       = aws_lambda_function.worker.arn
}

output "worker_function_name" {
  description = "Worker Lambda function name"
  value       = aws_lambda_function.worker.function_name
}
