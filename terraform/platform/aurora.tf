data "aws_rds_engine_version" "pg" {
  engine = "aurora-postgresql"
  latest = true
}

resource "aws_db_subnet_group" "aurora" {
  name       = var.name
  subnet_ids = module.vpc.private_subnets
}

resource "aws_security_group" "aurora" {
  name   = "${var.name}-aurora"
  vpc_id = module.vpc.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "aurora_from_nodes" {
  security_group_id            = aws_security_group.aurora.id
  referenced_security_group_id = module.eks.node_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_rds_cluster" "orders" {
  cluster_identifier          = "${var.name}-orders"
  engine                      = "aurora-postgresql"
  engine_version              = data.aws_rds_engine_version.pg.version
  database_name               = "orders"
  master_username             = "orders_admin"
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.aurora.name
  vpc_security_group_ids = [aws_security_group.aurora.id]
  storage_encrypted      = true
  skip_final_snapshot    = true

  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 2
  }
}

resource "aws_rds_cluster_instance" "orders" {
  identifier         = "${var.name}-orders-1"
  cluster_identifier = aws_rds_cluster.orders.id
  instance_class     = "db.serverless"
  engine             = aws_rds_cluster.orders.engine
  engine_version     = aws_rds_cluster.orders.engine_version
}