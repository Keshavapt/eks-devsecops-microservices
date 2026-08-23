# variables.tf — inputs expected from the root module when calling `module "vpc"`
variable "name" {
  description = "VPC name"
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR block"
  type        = string
}

variable "azs" {
  description = "Availability zones, list of 2 (us-east-1a / us-east-1b)"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "2 public subnet CIDRs (route out via IGW). Tagged kubernetes elb."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "2 private subnet CIDRs (route out via NAT). Tagged kubernetes internal-elb."
  type        = list(string)
}

variable "tags" {
  description = "Base resource tags"
  type        = map(string)
  default     = {}
}