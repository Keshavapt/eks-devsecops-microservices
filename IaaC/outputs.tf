# outputs.tf — expose the useful deployment outputs at the root level.

output "environment" {
  value = var.environment
}

output "ci_runner_public_ip" {
  description = "Public IP address of the EC2 CI Runner / SonarQube instance"
  value       = module.compute.runner_public_ip
}

output "ci_runner_instance_id" {
  description = "EC2 Runner instance id"
  value       = module.compute.runner_id
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "sonarqube_url" {
  description = "SonarQube Web UI access URL"
  value       = "http://${module.compute.runner_public_ip}:9000"
}

output "cluster_name" {
  description = "EKS cluster name (aws eks update-kubeconfig --name)"
  value       = module.eks.cluster_name
}

output "lb_controller_role_arn" {
  description = "IRSA role for the in-cluster AWS Load Balancer Controller (paste into K8s/alb-controller/01-service-account.yaml)"
  value       = module.alb.lb_controller_role_arn
}
