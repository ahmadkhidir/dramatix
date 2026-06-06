# ElastiCache Module — Redis for Dramatix.
#
# Creates a Redis cluster (single node for dev, cluster mode for prod)
# for caching continuity state and prompt templates.

resource "aws_elasticache_cluster" "main" {
  cluster_id           = "${var.project_name}-${var.environment}"
  engine              = "redis"
  engine_version      = "7.1"
  node_type           = var.node_type
  num_cache_nodes     = 1
  port                = 6379

  subnet_group_name  = "${var.project_name}-${var.environment}"
  security_group_ids = []

  tags = {
    Name        = "${var.project_name}-${var.environment}-redis"
    Environment = var.environment
  }
}

output "endpoint" {
  value = aws_elasticache_cluster.main.cache_nodes[0].address
}
