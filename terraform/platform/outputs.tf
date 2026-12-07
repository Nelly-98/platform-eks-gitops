output "vpc_id" {
  value = module.vpc.vpc_id
}

output "private_subnets" {
  value = module.vpc.private_subnets
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "ecr_url" {
  value = aws_ecr_repository.orders.repository_url
}

output "aurora_endpoint" {
  value = aws_rds_cluster.orders.endpoint
}

output "db_secret_arn" {
  value = aws_rds_cluster.orders.master_user_secret[0].secret_arn
}

output "msk_bootstrap" {
  value = aws_msk_cluster.this.bootstrap_brokers
}

output "opensearch_endpoint" {
  value = aws_opensearch_domain.this.endpoint
}