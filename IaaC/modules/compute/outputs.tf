# outputs.tf — expose runner connection details to the root
output "runner_id" {
  value = aws_instance.runner.id
}

output "runner_public_ip" {
  value = aws_instance.runner.public_ip
}

output "runner_ami_id" {
  value = coalesce(var.ami_id, data.aws_ami.ubuntu.id)
}