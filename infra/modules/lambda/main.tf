# Lambda Module — Serverless compute for Dramatix.
#
# Creates Lambda functions for:
#   - API handler (FastAPI + Mangum)
#   - Worker handler (SQS-triggered generation jobs)
#   - IAM roles with appropriate permissions
#   - VPC attachment for database access

resource "aws_lambda_function" "api" {
  function_name = "${var.project_name}-${var.environment}-api"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = var.lambda_runtime
  handler       = "app.main.handler"
  memory_size   = 512
  timeout       = 30

  # Deploy via CI/CD — placeholder package
  filename         = "placeholder.zip"
  source_code_hash = filebase64sha256("placeholder.zip")

  environment {
    variables = {
      DRAMATIX_DATABASE_URL = "postgresql+asyncpg://${var.db_username}:${var.db_password}@${var.db_endpoint}/${var.db_name}"
      DRAMATIX_REDIS_URL   = "redis://${var.redis_endpoint}:6379/0"
      DRAMATIX_ENVIRONMENT = var.environment
    }
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-api"
    Environment = var.environment
  }
}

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
}

output "api_function_arn" {
  value = aws_lambda_function.api.arn
}

output "api_function_name" {
  value = aws_lambda_function.api.function_name
}
