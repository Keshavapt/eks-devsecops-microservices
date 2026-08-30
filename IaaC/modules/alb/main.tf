# =============================================================================
#  MODULE: alb  —  AWS Load Balancer Controller IRSA role
#  Stage 2.9 · PURPOSE
# =============================================================================
#  This file currently implements the **IRSA role** for the AWS Load Balancer
#  Controller (a pod run inside the cluster that dynamically creates ALBs).
#
#  DEPENDENCY ORDER (why this is HERE, not in iam):
#     iam (roles) -> eks (cluster + nodegroup + OIDC) -> alb (this IRSA role)
#   The IRSA trust policy needs the cluster's OIDC provider, which only exists
#   AFTER eks is applied -> so it cannot live in iam. It belongs with alb.
#   Feed: eks_oidc_provider_arn / eks_oidc_provider_url from module.eks.
#
#  🎯 IRSA recap: pods get FINE-GRAINED AWS perms per service account, instead of
#  every pod inheriting the broad node role. The controller presents a signed
#  JWT (Kubernetes token) to STS, which verifies it via OIDC and hands it THIS
#  role's short-lived credentials.
# =============================================================================

# ---------------------------------------------------------------------------
#  1) TRUST POLICY — who can assume the role (the SERVICE ACCOUNT via OIDC)
#     Note: no service principal here (no "eks.amazonaws.com"). The identity is
#     "Federated" via the cluster's OIDC provider, bound to a specific service
#     account namespace + name.
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "lb_controller_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.eks_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.eks_oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "${var.eks_oidc_provider_url}:sub"
      values   = ["system:serviceaccount:${var.lb_controller_namespace}:${var.lb_controller_sa_name}"]
    }
  }
}

resource "aws_iam_role" "lb_controller" {
  name               = "${var.prefix}-lb-controller"
  assume_role_policy = data.aws_iam_policy_document.lb_controller_trust.json

  tags = {
    Name        = "${var.prefix}-lb-controller"
    Environment = var.environment
    Terraform   = "true"
  }
}

# ---------------------------------------------------------------------------
#  2) PERMISSION POLICY — WHAT the controller may do to AWS (create ALBs, SGs,
#     target-groups, listeners, ingress rules, certs, discovery).
data "aws_iam_policy_document" "lb_controller_permissions" {
  statement {
    effect  = "Allow"
    actions = [
      "acm:DescribeCertificate", "acm:ListCertificates", "acm:GetCertificate",
      "ec2:AuthorizeSecurityGroupIngress", "ec2:CreateSecurityGroup",
      "ec2:CreateTags", "ec2:DeleteTags", "ec2:DeleteSecurityGroup",
      "ec2:DescribeAccountAttributes", "ec2:DescribeAddresses",
      "ec2:DescribeInstances", "ec2:DescribeInstanceStatus",
      "ec2:DescribeInternetGateways", "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeSecurityGroups", "ec2:DescribeSubnets", "ec2:DescribeTags",
      "ec2:DescribeVpcs", "ec2:DescribeVpcPeeringConnections",
      "ec2:ModifyNetworkInterfaceAttribute", "ec2:RevokeSecurityGroupIngress",
      "elasticloadbalancing:AddListenerCertificates",
      "elasticloadbalancing:AddTags", "elasticloadbalancing:CreateListener",
      "elasticloadbalancing:CreateLoadBalancer", "elasticloadbalancing:CreateRule",
      "elasticloadbalancing:CreateTargetGroup",
      "elasticloadbalancing:DeleteListener",
      "elasticloadbalancing:DeleteLoadBalancer", "elasticloadbalancing:DeleteRule",
      "elasticloadbalancing:DeleteTargetGroup",
      "elasticloadbalancing:DeregisterTargets",
      "elasticloadbalancing:DescribeListenerCertificates",
      "elasticloadbalancing:DescribeListeners",
      "elasticloadbalancing:DescribeLoadBalancerAttributes",
      "elasticloadbalancing:DescribeLoadBalancers",
      "elasticloadbalancing:DescribeRules", "elasticloadbalancing:DescribeSSLPolicies",
      "elasticloadbalancing:DescribeTags", "elasticloadbalancing:DescribeTargetGroups",
      "elasticloadbalancing:DescribeTargetGroupAttributes",
      "elasticloadbalancing:DescribeTargetHealth",
      "elasticloadbalancing:ModifyListener",
      "elasticloadbalancing:ModifyLoadBalancerAttributes",
      "elasticloadbalancing:ModifyRule", "elasticloadbalancing:ModifyTargetGroup",
      "elasticloadbalancing:ModifyTargetGroupAttributes",
      "elasticloadbalancing:RegisterTargets",
      "elasticloadbalancing:RemoveListenerCertificates",
      "elasticloadbalancing:RemoveTags", "elasticloadbalancing:SetIpAddressType",
      "elasticloadbalancing:SetSecurityGroups", "elasticloadbalancing:SetSubnets",
      "elasticloadbalancing:SetRulePriorities",
      "elasticloadbalancing:SetWebACL",
      "iam:CreateServiceLinkedRole", "iam:GetServerCertificate",
      "iam:ListServerCertificates",
      "cognito-idp:DescribeUserPoolClient",
      "waf-regional:GetWebACLForResource", "waf-regional:GetWebACL",
      "waf-regional:AssociateWebACL", "waf-regional:DisassociateWebACL",
      "tag:GetResources", "tag:TagResources"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "lb_controller" {
  name   = "${var.prefix}-lb-controller-policy"
  role   = aws_iam_role.lb_controller.name
  policy = data.aws_iam_policy_document.lb_controller_permissions.json
}

# ---------------------------------------------------------------------------
#  NEXT (Stage 3 / later): the ALB itself.
#  Either (A) a Terraform aws_lb* here, OR (B) deploy the controller in-cluster
#  (Helm) referencing role_arn = aws_iam_role.lb_controller.arn, and let an
#  Ingress manifest create the ALB. (B) is recommended; the output
#  lb_controller_role_arn is what the Helm install / ServiceAccount uses.
# ---------------------------------------------------------------------------
