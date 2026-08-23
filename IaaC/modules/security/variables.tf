# variables.tf — inputs expected by the `security` module
variable "name" {
  description = "Security Group name"
  type        = string
}

variable "vpc_id" {
  description = "VPC in which this SG is created"
  type        = string
}

variable "ssh_ingress_cidr" {
  description = "CIDRs allowed to reach port 22 (least privilege). Example: your-ip/32"
  type        = list(string)
}

variable "sonarqube_ingress_cidr" {
  description = "CIDRs allowed to reach port 9000 (SonarQube UI)."
  type        = list(string)
}

variable "outbound_egress_cidr" {
  description = "Destination CIDRs for egress (default: 0.0.0.0/0)"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}