# terraform.tfvars — put your actual per-deployment values HERE (gitignored).
# This file holds values; variables.tf declares them. dev/prod share the code.

# ===== environment: change these to switch dev vs prod region =====
environment = "dev"
aws_region  = "us-east-1" # dev region
# aws_region            = "us-west-2"       # prod region (uncomment for prod)

# ===== VPC / network =====
vpc_name             = "first_vpc"
vpc_cidr_block       = "10.0.0.0/16"
availability_zones   = ["us-east-1a", "us-east-1b"]
public_subnet_cidrs  = ["10.0.101.0/24", "10.0.102.0/24"]
private_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24"]
cluster_name         = "EKS_three_tier_architecture"

# ===== security group (restrict these, do NOT keep 0.0.0.0/0) =====
runner_sg_name         = "allow_tls"
ssh_ingress_cidr       = ["<YOUR_PUBLIC_IP>/32"] # <-- replace
sonarqube_ingress_cidr = ["<YOUR_TEAM_CIDR>"]    # <-- replace

# ===== compute / runner =====
runner_name          = "Sonar_Qube_scans"
key_pair_name        = "kpt"
key_public_key_path  = "~/.ssh/kpt-keypair.pub" # local path to the .pub
ami_id               = ""                       # ''  -> auto-discover latest Ubuntu 22.04
runner_instance_type = "t3.micro"

# ===== s3 state backend =====
state_bucket    = "kpt-firstvpc" # MUST already exist before terraform init
artifact_bucket = "keshavabucketaugusts3"