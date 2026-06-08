# SQS Module — Generation job queue with dead-letter queue.
#
# Creates:
#   - Standard queue for generation jobs
#   - Dead-letter queue for failed jobs (after max receives)
#   - Appropriate IAM policies

resource "aws_sqs_queue" "dead_letter" {
  name = "${var.project_name}-${var.environment}-generation-dlq"

  message_retention_seconds = 1209600 # 14 days

  tags = {
    Name        = "${var.project_name}-${var.environment}-dlq"
    Environment = var.environment
  }
}

resource "aws_sqs_queue" "generation" {
  name = "${var.project_name}-${var.environment}-generation"

  visibility_timeout_seconds = 300    # 5 minutes (matches Lambda max timeout)
  message_retention_seconds  = 86400  # 24 hours
  max_message_size           = 262144 # 256 KB
  delay_seconds              = 0
  receive_wait_time_seconds  = 20

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dead_letter.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name        = "${var.project_name}-${var.environment}-generation"
    Environment = var.environment
  }
}

output "generation_queue_url" {
  value = aws_sqs_queue.generation.url
}

output "generation_queue_arn" {
  value = aws_sqs_queue.generation.arn
}

output "dead_letter_queue_url" {
  value = aws_sqs_queue.dead_letter.url
}

output "dead_letter_queue_arn" {
  value = aws_sqs_queue.dead_letter.arn
}
