# main.tf — key pair, AMI data source, and the EC2 CI Runner / SonarQube instance.

# Look up the latest Ubuntu 22.04 AMI (optional — or pass var.ami_id directly)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "kpt" {
  key_name   = var.key_pair_name
  public_key = file(var.key_public_key_path)
}

# The runner.
# LIFECYCLE POLICY (24-Aug): DEV stack -> intentionally destroyed between
# sessions to stop billing, so prevent_destroy stays OFF here. Re-enable in prod.
resource "aws_instance" "runner" {
  ami                         = coalesce(var.ami_id, data.aws_ami.ubuntu.id)
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = var.security_group_ids
  key_name                    = aws_key_pair.kpt.key_name
  associate_public_ip_address = true
  root_block_device {
    volume_size = var.root_volume_size
    volume_type = var.root_volume_type
  }

  tags = {
    Name = var.name
  }

  lifecycle {
    # prevent_destroy = true   # DEV: disabled for budget-cycling — re-enable in PROD stack
    ignore_changes = [ami, user_data, key_name]
  }
}