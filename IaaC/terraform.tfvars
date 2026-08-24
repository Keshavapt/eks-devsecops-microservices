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
runner_sg_name = "allow_tls"
# --- Runner access control (least privilege) ---------------------------------
# WHO actually needs these ports? (architecture insight!)
#   :22   -> ONLY you, from your laptop (admin shell)
#   :9000 -> ONLY your browser for the SonarQube UI.
#            The GitLab runner talks to SonarQube over localhost because BOTH
#            live on the same EC2 box -> no CI/team CIDRs needed inbound!
#
# WHY /32: a single-IP CIDR = maximum precision (one host, not a neighborhood).
#
# DYNAMIC-IP REALITY: home ISP IPs rotate every few days/weeks. When yours
# changes: edit these two lines -> `terraform apply` (~30s, SG-only change).
# Annoyance is the price of safety; alternatives: ISP /24 block (weaker) or
# a static-IP VPN (company-grade).
ssh_ingress_cidr       = ["49.37.147.179/32"]
sonarqube_ingress_cidr = ["49.37.147.179/32"]

# ===== compute / runner =====
runner_name          = "Sonar_Qube_scans"
key_pair_name        = "kpt"
key_public_key_path  = "~/.ssh/kpt-keypair.pub" # local path to the .pub
ami_id               = ""                       # ''  -> auto-discover latest Ubuntu 22.04
runner_instance_type = "t3.micro"

# ===== s3 state backend =====
state_bucket    = "kpt-devvpc" # MUST already exist before terraform init
artifact_bucket = "keshavabucketaugusts3"
