# =============================================================================
#  MODULE: iam  —  EKS IAM roles (cluster role + node role + instance profile)
#  Stage 2.9 · PURPOSE / CONFIGURATION GUIDE
# =============================================================================
#  This module creates the IAM identities EKS needs BEFORE the cluster exists.
#  Its ARNs must be wired from root main.tf into the `eks` and `alb` modules.
#
#  ⚠️  The earlier scaffold had two roles both named `aws_iam_role.role` and a
#  shared assume-role document — that is INVALID and was removed. Rebuild below.
#
# ---------------------------------------------------------------------------
#  RESOURCES TO CREATE (implement this in HCL):
# ---------------------------------------------------------------------------
#
#  1) CLUSTER IAM ROLE  ->  resource "aws_iam_role" "<prefix>-cluster"
#     - name             = "${var.name_prefix}-cluster"
#     - assume_role_policy (data "aws_iam_policy_document"): principal
#           type  = "Service"
#           identifiers = ["eks.amazonaws.com"]    # ONLY EKS may assume it
#     - aws_iam_role_policy_attachment: AmazonEKSClusterPolicy (arn
#           arn:aws:iam::aws:policy/AmazonEKSClusterPolicy)
# 

data "aws_iam_policy_document" "cluster_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}
resource "aws_iam_role" "cluster"{
  name             = "${var.name_prefix}-cluster"
  assume_role_policy = data.aws_iam_policy_document.cluster_role.json
}
# ── CLUSTER ROLE POLICY ────────────────────────────────────────────────────
# WHY AmazonEKSClusterPolicy on the cluster role:
#   The EKS *control plane* (the managed master nodes AWS runs for you) assumes
#   THIS role so it can manage AWS resources on your behalf, e.g.:
#     • provision network interfaces (ENI) the cluster attaches to subnets
#     • create/attach load balancers & security groups it needs
#     • join worker nodes and register them with the cluster
#   Without it the control plane cannot create the VPC backing / dependencies.
#   This is the ONLY policy on the cluster role — it owns EKS-wide control-plane
#   tasks. (AWS-managed ARN is stable, so hardcoding the literal is standard.)
resource "aws_iam_role_policy_attachment" "cluster_attach" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}


#  2) NODE IAM ROLE  ->  resource "aws_iam_role" "<prefix>-node"
#     - name             = "${var.name_prefix}-node"
#     - assume_role_policy: principal type "Service" identifiers = ["ec2.amazonaws.com"]
#       (nodes are EC2-backed — they assume this role, NOT eks)
#     - attachments (arn: arn:aws:iam::aws:policy/...):
#           AmazonEKSWorkerNodePolicy
#           AmazonEKS_CNI_Policy
#           AmazonEC2ContainerRegistryReadOnly
#
data "aws_iam_policy_document" "node_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}
resource "aws_iam_role" "node"{
  name             = "${var.name_prefix}-node"
  assume_role_policy = data.aws_iam_policy_document.node_role.json
}

# ── NODE ROLE POLICIES (3, each for a different job) ───────────────────────
#  1) AmazonEKSWorkerNodePolicy  — lets the WORKER NODES themselves work:
#       the kubelet on each node registers with the EKS control plane and keeps
#       a live connection & heartbeat with the cluster. Without it nodes spin up
#       but never join the cluster.
resource "aws_iam_role_policy_attachment" "node_worker" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

#  2) AmazonEKS_CNI_Policy  → powers the VPC CNI *networking plugin*: lets the CNI (the thing that gives every pod an IP + network) manage Elastic Network Interfaces (ENIs), assign secondary IPs, and apply security groups inside the VPC. Without it pods have NO network.
resource "aws_iam_role_policy_attachment" "node_cni" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

#  3) AmazonEC2ContainerRegistryReadOnly  → lets nodes PULL images: the runtime fetches container images from ECR for every deployment. Without it nodes can't download your images -> CrashLoop / ImagePullBackOff.
resource "aws_iam_role_policy_attachment" "node_ecr" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}


# ── NODE INSTANCE PROFILE ─────────────────────────────────────────────────
# WHY it exists: an *instance profile* is the carrier that hands an IAM role to
#   an EC2 instance / Auto-Scaling Group at launch time. It's literally required
#   so EC2 can assume the node role and attach its policies.
#
# ⚠️ IMPORTANT nuance for OUR setup:
#   `aws_eks_node_group` (EKS-MANAGED node group) takes `node_role_arn` DIRECTLY
#   and manages the underlying instances for us — it does NOT need this profile.
#   The instance profile is only required if you later switch to SELF-MANAGED
#   nodes (your own ASG running EKS AMIs). 
#   → Keep it if you might go self-managed someday; otherwise it's harmless but
#     unused. (I kept it + its output so both paths are covered.)
resource "aws_iam_instance_profile" "node_profile" {
  name = "${var.name_prefix}-node"
  role = aws_iam_role.node.name
}


#  4) OPTIONAL — IRSA role for the AWS Load Balancer Controller:
#       either here OR in modules/alb (pick ONE place, do not duplicate).
#       Requires the EKS OIDC provider (see modules/eks), then:
#       - data "aws_iam_policy_document": Condition "oidc.eks.../sub" /
#         "aud" = "sts.amazonaws.com"
#       - aws_iam_role "<prefix>-lb-controller" + custom ALB policy


#  WIRING (root main.tf):
#      module.iam.cluster_role_arn  -> module.eks.cluster_role_arn (role_arn)
#      module.iam.node_role_arn     -> module.eks.node_role_arn
#      module.iam.node_instance_profile -> module.eks.node_instance_profile
# ---------------------------------------------------------------------------
