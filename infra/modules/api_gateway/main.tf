# API Gateway Module — HTTP API + WebSocket API for Dramatix.
#
# Creates:
#   - HTTP API proxying to the API Lambda
#   - WebSocket API for generation progress streaming
#   - Custom domain configuration (Phase 1)

resource "aws_apigatewayv2_api" "http" {
  name          = "${var.project_name}-${var.environment}"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"]
    allow_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
    allow_headers = ["Content-Type", "Authorization"]
    max_age       = 3600
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}"
    Environment = var.environment
  }
}

output "api_url" {
  value = aws_apigatewayv2_api.http.api_endpoint
}
