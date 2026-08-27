# variables.tf — every input the root config needs.
# Actual VALUES live in terraform.tfvars so dev/prod / region change one file only.

# --- deployment / env ---
variable "environment" {
  description = "Environment label: dev | prod"
  type        = string
}

variable "aws_region" {
  description = "AWS region (dev/prod regions can differ). Value set in terraform.tfvars"
  type        = string
}

# --- VPC / network (fed into the vpc module) ---
variable "vpc_name" {
  type = string
}

variable "vpc_cidr_block" {
  description = "VPC CIDR block, e.g. 10.0.0.0/16"
  type        = string
}

variable "availability_zones" {
  description = "List of 2 AZs, e.g. [us-east-1a, us-east-1b]"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "2 public subnet CIDRs (IGW routed)"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "2 private subnet CIDRs (NAT routed)"
  type        = list(string)
}

variable "cluster_name" {
  description = "EKS cluster name (also used to tag subnets for the ELB controller)"
  type        = string
}

# --- security (passed into the security module) ---
variable "runner_sg_name" {
  type = string
}

variable "ssh_ingress_cidr" {
  description = "CIDRs allowed to reach SSH :22 (least privilege, NOT 0.0.0.0/0)"
  type        = list(string)
}

variable "sonarqube_ingress_cidr" {
  description = "CIDRs allowed to reach SonarQube :9000"
  type        = list(string)
}

# --- compute / runner (passed into the compute module) ---
variable "runner_name" {
  type = string
}

variable "key_pair_name" {
  description = "Name of the AWS key pair for the runner"
  type        = string
}

variable "key_public_key_path" {
  description = "Path to the .pub key registered with AWS (passed to file())"
  type        = string
}

variable "ami_id" {
  description = "Ubuntu 22.04 AMI id; leave empty ('') to auto-discover the latest"
  type        = string
  default     = ""
}

variable "runner_instance_type" {
  type    = string
  default = "t3.micro"
}

# --- remote state bucket (S3 backend) ---
variable "state_bucket" {
  description = "S3 bucket used to store Terraform state (must already exist)"
  type        = string
}

# --- artifacts bucket (application data, NOT tfstate) ---
variable "artifact_bucket" {
  description = "S3 bucket name for application assets/artifacts (NOT the tfstate bucket)"
  type        = string
}

# --- EKS (module.eks) ---
variable "eks_node_instance_type" {
  description = "EC2 instance type for the EKS worker nodes"
  type        = string
  default     = "t3.medium"
}

variable "eks_admin_iam_role_arn" {
  description = "IAM role/user ARN granted kubectl ClusterAdmin (set in tfvars; '' = skip)"
  type        = string
  default     = ""
}
# =============================================================================
#  Stage 2.9 — VARIABLES TO ADD (comment-only requirements; uncomment & declare
#  as you implement the corresponding modules). Values live in terraform.tfvars.
# =============================================================================
# -- EKS (module.eks) --
# (eks_node_instance_type / eks_admin_iam_role_arn now declared above)

# -- DATA (module.data) --
# variable "db_username"           { type = string }
# variable "db_name"               { type = string; default = "template_3tier" }
# variable "db_password"           { type = string; sensitive = true }  # prefer random_password
# variable "rds_multi_az"          { type = bool;   default = false }   # true for prod
# variable "redis_node_type"       { type = string; default = "cache.t3.micro" }

# -- ALB (module.alb) --
# variable "alb_https_cidr"        { type = list(string); default = ["0.0.0.0/0"] }
# variable "cert_arn"              { type = string; default = "" }  # ACM, prod only
# ---------------------------------------------------------------------------