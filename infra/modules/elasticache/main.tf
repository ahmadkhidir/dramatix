# ElastiCache Module — Redis for Dramatix.
#
# Creates a Redis cluster (single node for dev, cluster mode for prod)
# for caching continuity state and prompt templates.
# Includes a subnet group and security group for VPC access.

# ── Subnet Group ──────────────────────────────────────────────────────────────

resource "aws_elasticache_subnet_group" "main" {
  name       = "${var.project_name}-${var.environment}"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name        = "${var.project_name}-${var.environment}"
    Environment = var.environment
  }
}

# ── Security Group ────────────────────────────────────────────────────────────

resource "aws_security_group" "redis" {
  name        = "${var.project_name}-${var.environment}-redis-sg"
  description = "Security group for ElastiCache Redis — allows Lambda access"
  vpc_id      = var.vpc_id

  ingress {
    description = "Redis from within VPC"
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-redis-sg"
    Environment = var.environment
  }
}

# ── Redis Cluster ─────────────────────────────────────────────────────────────

resource "aws_elasticache_cluster" "main" {
  cluster_id      = "${var.project_name}-${var.environment}"
  engine          = "redis"
  engine_version  = "7.1"
  node_type       = var.node_type
  num_cache_nodes = 1
  port            = 6379

  subnet_group_name  = aws_elasticache_subnet_group.main.name
  security_group_ids = [aws_security_group.redis.id]

  tags = {
    Name        = "${var.project_name}-${var.environment}-redis"
    Environment = var.environment
  }
}

# ── Outputs ───────────────────────────────────────────────────────────────────

output "endpoint" {
  description = "Redis primary endpoint address"
  value       = aws_elasticache_cluster.main.cache_nodes[0].address
}

output "port" {
  description = "Redis port"
  value       = aws_elasticache_cluster.main.port
}

output "redis_security_group_id" {
  description = "Redis security group ID (for Lambda SG rules)"
  value       = aws_security_group.redis.id
}
