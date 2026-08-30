# =============================================================================
#  MODULE: eks — input variables (fed from root main.tf)
# =============================================================================
variable "cluster_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "cluster_version" {
  type    = string
  default = "1.30"
}

variable "cluster_role_arn" {
  description = "From module.iam.cluster_role_arn"
  type        = string
}

variable "node_role_arn" {
  description = "From module.iam.node_role_arn"
  type        = string
}

variable "private_subnet_ids" {
  description = "From module.vpc.private_subnet_ids"
  type        = list(string)
}

variable "node_group_name" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t3.medium"
}

variable "node_desired_size" {
  type    = number
  default = 1
}

variable "node_max_size" {
  type    = number
  default = 2
}

variable "node_min_size" {
  type    = number
  default = 1
}

variable "node_disk_size" {
  type    = number
  default = 20
}

variable "node_ami_type" {
  description = "Node group AMI family. AL2023_x86_64_STANDARD = currently supported default; AL2_x86_64 is no longer published for new 1.30 clusters"
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "node_max_unavailable" {
  type    = number
  default = 1
}

variable "admin_iam_role_arn" {
  description = "IAM role/user ARN granted ClusterAdmin for kubectl ('' to skip)"
  type        = string
  default     = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}
# ---------------------------------------------------------------------------
