# main.tf — VPC, 2 public + 2 private subnets, IGW, NAT gateway, route tables.
# The private subnets keep the "internal-elb" Kubernetes tag so EKS can find them.

resource "aws_vpc" "this" {
  cidr_block           = var.cidr_block
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.tags, { Name = var.name })
}

# ----- Two PUBLIC subnets (IGW, ALB + CI runner live here) -----
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = true

  tags = {
    "kubernetes.io/role/elb"                    = "1"
    "kubernetes.io/cluster/${var.tags.Cluster}" = "owned"
  }
}

# ----- Two PRIVATE subnets (EKS worker nodes + DBs live here, NAT only) -----
resource "aws_subnet" "private" {
  count                   = 2
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = false #this is to map if its public or private subnet

  tags = {
    "kubernetes.io/role/internal-elb"           = "1"
    "kubernetes.io/cluster/${var.tags.Cluster}" = "owned"
  }
}

# -- Internet Gateway (IGW) for public subnets --
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.this.id
}

# ---------- Elastic IP (allocation) for the NAT gateway ----------
resource "aws_eip" "nat" {
  # Elastic IP used as the NAT gateway's public allocation.
  # `domain = "vpc"` scopes the EIP to this VPC (the old `vpc = true` is deprecated).
  # (No subnet_id here — the NAT gateway binds to a public subnet and references
  #  this allocation id.)
  domain = "vpc"
}

# ---------- NAT gateway (attached to a PUBLIC subnet) ----------
resource "aws_nat_gateway" "nat" {
  subnet_id     = aws_subnet.public[0].id
  allocation_id = aws_eip.nat.id

  tags = {
    Name = coalesce(var.tags.Name, "mynatgw_1")
  }

  # ensure ordering: NAT needs the IGW present first
  depends_on = [aws_internet_gateway.igw]
}

# ---------- PUBLIC route table (0.0.0.0/0 -> IGW) ----------
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public_rt.id
}

# ---------- PRIVATE route table (0.0.0.0/0 -> NAT) ----------
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
}

resource "aws_route_table_association" "private" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private_rt.id
}