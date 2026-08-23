# outputs.tf — expose the runner SG id to callers
output "runner_sg_id" {
  value = aws_security_group.runner.id
}