# main.tf — Security Group(s). 
# Ingress: 22 (SSH, restricted) + 9000 (SonarQube, restricted).
# Egress: all outbound allowed (default 0.0.0.0/0).
# NOTE: you already correctly moved 9000 from `egress` to `ingress` — keeping that.

resource "aws_security_group" "runner" {
  name        = var.name
  description = "EC2 CI Runner / SonarQube security group"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.ssh_ingress_cidr # restricted, NOT 0.0.0.0/0
  }

  ingress {
    from_port   = 9000
    to_port     = 9000
    protocol    = "tcp"
    cidr_blocks = var.sonarqube_ingress_cidr # restricted to your team CIDR
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = var.outbound_egress_cidr
  }

  tags = {
    Name = var.name
  }
}