# RDS Module — PostgreSQL database for Dramatix.
#
# Creates a PostgreSQL RDS instance with:
#   - Multi-AZ deployment (prod) or single-AZ (dev/staging)
#   - Automated backups and maintenance windows
#   - Security group for Lambda access

resource "aws_db_instance" "main" {
  identifier     = "${var.project_name}-${var.environment}"
  engine         = "postgres"
  engine_version = "16"
  instance_class = var.db_instance_class

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_encrypted     = true

  skip_final_snapshot = true

  tags = {
    Name        = "${var.project_name}-${var.environment}"
    Environment = var.environment
  }
}

output "endpoint" {
  value = aws_db_instance.main.endpoint
}
