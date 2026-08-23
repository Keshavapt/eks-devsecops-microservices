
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
