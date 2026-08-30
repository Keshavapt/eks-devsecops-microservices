# =============================================================================
#  MODULE: data  —  RDS PostgreSQL (Multi-AZ) + ElastiCache Redis
#  Stage 2.9 · PURPOSE / CONFIGURATION GUIDE (implement as HCL below)
# =============================================================================
#  The 3rd tier. Lives in PRIVATE subnets, reachable only from the EKS nodes
#  + api-gateway/payment/auth via a dedicated security group (NOT public).
#
# ---------------------------------------------------------------------------
#  A) RDS POSTGRESQL (used by auth + product + payment):
#      resource "aws_db_subnet_group" "db"     # the 2 private subnets
#      resource "aws_security_group" "rds"     # tcp 5432 ingress from nodes-only SG
#      resource "aws_db_instance" "postgres"
#        - engine = "postgres" ; engine_version (e.g. "16.x")
#        - instance_class (dev "db.t3.micro"; prod Multi-AZ "db.t3.medium")
#        - multi_az = var.multi_az   # FALSE dev (cost), TRUE prod
#        - db_name / username / password   (password via `random_password` + SSM
#          Secrets Manager — NEVER commit a plaintext password to tfvars)
#        - vpc_security_group_ids = [rds_sg]
#        - db_subnet_group_name   = aws_db_subnet_group.db.name
#        - storage_encrypted = true ; backup_retention_period (e.g. 7 prod/0 dev)
#        - skip_final_snapshot or final_snapshot_identifier
#        - deletion_protection = true for prod only
#      NOTE: one DB can serve multiple services OR one DB per service — single
#      DB here is fine for dev/learning (create separate dbs per app later).
#
#  B) ELASTICACHE REDIS (used by notification/cart):
#      resource "aws_security_group" "redis"   # tcp 6379 ingress from nodes SG
#      resource "aws_elasticache_subnet_group" "redis"
#      resource "aws_elasticache_cluster" "redis"
#        - engine = "redis" ; node_type (dev "cache.t3.micro")
#        - num_cache_nodes = 1 (or cluster mode for prod)
#        - port = 6379 ; security_group_ids / subnet_group_name
#        - parameter_group_name (redis7)
#        - snapshot_retention_limit >0 for prod only
#
#  C) (optional) AWS Secrets Manager / SSM Parameter Store
#        to hold DB credentials securely and inject into EKS via CSI
#        Secrets Store Driver in Stage 3.
#
# ---------------------------------------------------------------------------
#  VARIABLES to declare (variables.tf):  environment, private_subnet_ids,
#      node_security_group_id (from eks), instance classes, multi_az, db_name,
#      db_username, db_password (use random_password provider), redis_node_type.
#  OUTPUTS to expose (outputs.tf):  rds_endpoint, rds_port, redis_endpoint,
#      redis_port, rds_security_group_id, redis_security_group_id.
#  ROOT wiring:  module.data.private_subnet_ids = module.vpc.private_subnet_ids
# ---------------------------------------------------------------------------