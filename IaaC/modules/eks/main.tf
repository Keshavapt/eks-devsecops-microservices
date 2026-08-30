# =============================================================================
#  MODULE: eks  —  EKS cluster + node group + OIDC provider + addons
#  Stage 2.9 · PURPOSE
# =============================================================================
#  Depends on:
#     module.iam.cluster_role_arn  (control-plane role)
#     module.iam.node_role_arn     (worker-node role)
#     module.vpc.private_subnet_ids (EKS nodes + cluster run in PRIVATE subnets)
#
#  Order inside this file matches a working EKS bootstrap:
#     cluster -> OIDC provider (uses the cluster's identity) -> node group -> addons
#
#  NOTE: cluster create takes ~15 min; node group ~5-10 min more. Budget for it.

# The `tls` provider is only used here (to derive the OIDC thumbprint).
terraform {
  required_providers {
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

# ---------------------------------------------------------------------------
#  1) EKS CLUSTER CONTROL PLANE
#     WHY private subnets? Control-plane ENIs + worker nodes go in the private
#     tier (no public IP), but endpoint_public_access stays ON for dev so our
#     local kubectl can reach it. Set both endpoints properly for prod.
# ---------------------------------------------------------------------------
resource "aws_eks_cluster" "this" {
  name     = var.cluster_name
  role_arn = var.cluster_role_arn
  version  = var.cluster_version

  vpc_config {
    subnet_ids              = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = true   # dev only — flip to false + VPN for prod
  }

  tags = merge(var.tags, {
    Name        = var.cluster_name
    Environment = var.environment
    Terraform   = "true"
    Cluster     = var.cluster_name
  })

  # Let the node group + OIDC provider wait for the control plane.
  depends_on = []
}

# ---------------------------------------------------------------------------
#  2) OIDC PROVIDER (IRSA foundation)
#     Verifies pod JWTs so pods can assume IAM roles (used by ALB controller,
#     CloudWatch addon, etc.). Registered so the trust policy in module.alb
#     (principal = Federated -> THIS provider) actually resolves.
# ---------------------------------------------------------------------------
data "tls_certificate" "cluster" {
  url = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "cluster" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.cluster.certificates[0].sha1_fingerprint]
  url             = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

# ---------------------------------------------------------------------------
#  3) EKS NODE GROUP (managed worker nodes)
#     Uses the NODE role (module.iam.node_role_arn) — NOT the profile; managed
#     node groups take the role ARN directly.
# ---------------------------------------------------------------------------
resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = var.node_group_name
  node_role_arn   = var.node_role_arn
  instance_types  = [var.instance_type]
  subnet_ids      = var.private_subnet_ids

  # AL2023 — the currently supported EKS AMI family.
  # (AL2 EKS AMIs are no longer published for new 1.30 clusters; without this
  #  line the default falls back to AL2_x86_64 and CreateNodegroup fails with
  #  "Requested AMI for this version 1.30 is not supported".)
  ami_type = var.node_ami_type

  scaling_config {
    desired_size = var.node_desired_size
    max_size     = var.node_max_size
    min_size     = var.node_min_size
  }

  disk_size = var.node_disk_size

  update_config {
    max_unavailable = var.node_max_unavailable
  }

  tags = merge(var.tags, {
    Name        = var.node_group_name
    Environment = var.environment
  })

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

# ---------------------------------------------------------------------------
#  4) EKS AUTH — grant the bootstrapping IAM user ClusterAdmin so `kubectl`
#     works right after apply (otherwise you get "Unauthorized").
# ---------------------------------------------------------------------------
resource "aws_eks_access_entry" "admin" {
  count = var.admin_iam_role_arn != "" ? 1 : 0

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = var.admin_iam_role_arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "admin" {
  count = var.admin_iam_role_arn != "" ? 1 : 0

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = var.admin_iam_role_arn
  access_scope {
    type = "cluster"
  }
  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
}

# ---------------------------------------------------------------------------
#  5) EKS ADDONS (required core networking/DNS components).
#     NOTE: for EKS >= 1.23 the CNI images are pulled from ECR managed by the
#     vpc-cni addon itself; the node role still needs the CNI policy for ENI
#     management. coredns/kube-proxy keep the cluster self-consistent.
# ---------------------------------------------------------------------------
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "vpc-cni"
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "kube-proxy"
}

# coredns runs as a Deployment (2 replicas) — it CANNOT reach ACTIVE with zero
# worker nodes (that is what caused the 20-min DEGRADED timeout on first apply).
# Ordering it after the node group guarantees pods can schedule immediately.
resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "coredns"

  depends_on = [aws_eks_node_group.this]
}
