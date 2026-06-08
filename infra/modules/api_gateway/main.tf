# API Gateway Module — HTTP API + WebSocket API for Dramatix.
#
# Creates:
#   - HTTP API proxying all routes to the API Lambda
#   - JWT authorizer (Firebase Auth) — validates tokens at the edge
#   - Stage with auto-deploy for the HTTP API
#   - Lambda permission for API Gateway invocation
#   - WebSocket API stub (full implementation in Slice 1.9)

# ── HTTP API ──────────────────────────────────────────────────────────────────

resource "aws_apigatewayv2_api" "http" {
  name          = "${var.project_name}-${var.environment}"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"]
    allow_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
    allow_headers = ["Content-Type", "Authorization", "X-Requested-With"]
    max_age       = 3600
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}"
    Environment = var.environment
  }
}

# ── JWT Authorizer (Firebase Auth) ─────────────────────────────────────────────
# Validates Firebase-issued JWTs at the API Gateway edge before requests
# reach Lambda. This avoids Lambda cold starts for unauthorized requests.
# JWKS URI and issuer are standard Firebase Auth endpoints.
# See: https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library

resource "aws_apigatewayv2_authorizer" "firebase_jwt" {
  api_id           = aws_apigatewayv2_api.http.id
  authorizer_type  = "JWT"
  name             = "${var.project_name}-${var.environment}-firebase-jwt"
  identity_sources = ["$request.header.Authorization"]

  jwt_configuration {
    # Firebase's standard JWKS endpoint for token signing verification
    audience = [var.firebase_project_id]
    issuer   = "https://securetoken.google.com/${var.firebase_project_id}"
  }
}

# ── Lambda Integration ────────────────────────────────────────────────────────

resource "aws_apigatewayv2_integration" "lambda" {
  api_id                 = aws_apigatewayv2_api.http.id
  integration_type       = "AWS_PROXY"
  integration_uri        = var.lambda_api_function_arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

# ── Default Route (catch-all proxy to Lambda) ─────────────────────────────────
# All requests pass through the JWT authorizer before reaching Lambda.
# FastAPI middleware performs secondary validation (custom claims, tier checks).

resource "aws_apigatewayv2_route" "default" {
  api_id             = aws_apigatewayv2_api.http.id
  route_key          = "$default"
  target             = "integrations/${aws_apigatewayv2_integration.lambda.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.firebase_jwt.id
}

# ── Stage ─────────────────────────────────────────────────────────────────────

resource "aws_apigatewayv2_stage" "main" {
  api_id      = aws_apigatewayv2_api.http.id
  name        = var.environment
  auto_deploy = true

  tags = {
    Name        = "${var.project_name}-${var.environment}"
    Environment = var.environment
  }
}

# ── Lambda Permission (allow API Gateway to invoke) ───────────────────────────

resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke-${var.environment}"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_api_function_name
  principal     = "apigateway.amazonaws.com"

  # Limit to this specific API's default route
  source_arn = "${aws_apigatewayv2_api.http.execution_arn}/*/*"
}

# ── WebSocket API (stub — full implementation in S-1.9) ───────────────────────
# WebSocket API for generation progress streaming.
# Created as a placeholder resource; routes and integration will be added in Slice 1.9.

resource "aws_apigatewayv2_api" "websocket" {
  name                       = "${var.project_name}-${var.environment}-ws"
  protocol_type              = "WEBSOCKET"
  route_selection_expression = "$request.body.action"

  tags = {
    Name        = "${var.project_name}-${var.environment}-ws"
    Environment = var.environment
  }
}

# ── Outputs ───────────────────────────────────────────────────────────────────

output "api_url" {
  description = "HTTP API Gateway invoke URL"
  value       = aws_apigatewayv2_stage.main.invoke_url
}

output "api_id" {
  description = "HTTP API Gateway ID"
  value       = aws_apigatewayv2_api.http.id
}

output "api_execution_arn" {
  description = "HTTP API Gateway execution ARN"
  value       = aws_apigatewayv2_api.http.execution_arn
}

output "websocket_api_id" {
  description = "WebSocket API Gateway ID (stub)"
  value       = aws_apigatewayv2_api.websocket.id
}

output "websocket_api_endpoint" {
  description = "WebSocket API Gateway endpoint"
  value       = aws_apigatewayv2_api.websocket.api_endpoint
}
