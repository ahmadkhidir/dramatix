variable "environment" { type = string }
variable "project_name" { type = string }
variable "firebase_project_id" {
  description = "Firebase project ID for JWT issuer/audience validation"
  type        = string
}
variable "lambda_api_function_arn" { type = string }
variable "lambda_api_function_name" { type = string }
