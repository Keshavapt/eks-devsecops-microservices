
# main.tf — composition root. Calls the reusable modules and wires their outputs.
# (Original flat resources were moved into modules/ to keep this thin.)

# ================= VPC / Network =================
module "vpc" {
  source = "./modules/vpc"

  name                 = var.vpc_name
  cidr_block           = var.vpc_cidr_block
  azs                  = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs

  tags = {
    Name        = var.vpc_name
    Environment = var.environment
    Terraform   = "true"
    Cluster     = var.cluster_name
  }
}

# ================= Security =================
module "security" {
  source = "./modules/security"

  name                   = var.runner_sg_name
  vpc_id                 = module.vpc.vpc_id
  ssh_ingress_cidr       = var.ssh_ingress_cidr
  sonarqube_ingress_cidr = var.sonarqube_ingress_cidr
}

# ================= Compute (CI Runner / SonarQube) =================
module "compute" {
  source = "./modules/compute"

  name                = var.runner_name
  subnet_id           = module.vpc.public_subnet_ids[0]
  security_group_ids  = [module.security.runner_sg_id]
  key_pair_name       = var.key_pair_name
  key_public_key_path = var.key_public_key_path
  ami_id              = var.ami_id
  instance_type       = var.runner_instance_type
}

# =============================================================================
#  Stage 2.9 — MODULES TO WIRE (implement `iam`, `eks`, `alb`, `data` first).
#  Commented wiring examples — unblock/implement inside each module, then
#  uncomment these calls once the module's variables/outputs exist.
# =============================================================================

#  ------------------- IAM (EKS roles) -------------------
module "iam" {
  source = "./modules/iam"

  name_prefix = "robot-shop-${var.environment}"
  # cluster:  aws_iam_role (assume eks*) + AmazonEKSClusterPolicy
  # node:     aws_iam_role (assume ec2*) + Worker/CNI/ECR policies + instance profile
  # (exports: cluster_role_arn, node_role_arn, node_instance_profile)
}

#  ------------------- EKS (cluster + node group + OIDC) -------------------
module "eks" {
  source = "./modules/eks"

  cluster_name       = var.cluster_name
  cluster_version    = "1.30"
  environment        = var.environment
  cluster_role_arn   = module.iam.cluster_role_arn
  node_role_arn      = module.iam.node_role_arn
  private_subnet_ids = module.vpc.private_subnet_ids
  node_group_name    = "robot-shop-${var.environment}-nodes"
  instance_type      = var.eks_node_instance_type
  admin_iam_role_arn = var.eks_admin_iam_role_arn
  tags               = { Environment = var.environment, Terraform = "true" }
}

#  ------------------- ALB (LBC IRSA role for the in-cluster controller) -------
#  NOTE: this only creates the IAM role the in-cluster controller pod assumes.
#  The controller + ALB are deployed via kubectl manifests in ../K8s/alb-controller/
#  (no Helm). The ALB itself appears when an Ingress is applied in Stage 3.
module "alb" {
  source = "./modules/alb"

  prefix                = "robot-shop-${var.environment}"
  environment           = var.environment
  eks_oidc_provider_arn = module.eks.oidc_provider_arn
  eks_oidc_provider_url = module.eks.oidc_provider_url
}

#  ------------------- DATA (RDS Postgres + ElastiCache Redis) -------------------
# module "data" {
#   source = "./modules/data"
#
#   environment        = var.environment
#   private_subnet_ids = module.vpc.private_subnet_ids
#   node_security_group_id = module.eks.node_security_group_id
#   db_name            = var.environment   # env-scoped
#   db_username        = var.db_username
#   multi_az           = var.environment == "prod"
#   tags               = { Environment = var.environment }
# }

# =============================================================================
#  NEXT: after defining module vars/outputs, run:
#     terraform init -backend-config=environments/dev.backend.hcl
#     terraform validate
#     terraform plan   ->  review EKS/RDS/Redis adds   ->  terraform apply
# =============================================================================
