# variables.tf — inputs for the `compute` (CI runner) module
variable "name" {
  description = "EC2 instance name tag"
  type        = string
}

variable "subnet_id" {
  description = "Public subnet to launch the runner into"
  type        = string
}

variable "security_group_ids" {
  description = "List of SG ids to attach to the runner"
  type        = list(string)
}

variable "key_pair_name" {
  description = "Existing AWS key pair name"
  type        = string
}

variable "key_public_key_path" {
  description = "Local path to the public key file registered as key_pair"
  type        = string
}

variable "ami_id" {
  description = "Ubuntu 22.04 AMI id OR a data-source lookup"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the runner"
  type        = string
  default     = "t3.micro"
}

variable "root_volume_size" {
  type    = number
  default = 30
}

variable "root_volume_type" {
  type    = string
  default = "gp3"
}