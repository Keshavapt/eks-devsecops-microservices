# =============================================================================
#  MODULE: iam — input variables (CONFIGURATION GUIDE — declare these, no code)
# =============================================================================
#  Declare the inputs this module consumes. Values come from the ROOT
#  terraform.tfvars and are passed in via the root main.tf module call.

variable "name_prefix" {
  description = "Prefix for every IAM role name, e.g. robot-shop-dev"
  type        = string
 }
# (Recommended: one var per resource you build so it can be prefixed uniquely.)

# ---------------------------------------------------------------------------
#  You may also need (only if you keep ALB-controller IRSA in this module):
#   cluster_oidc_provider_arn   string  # from module.eks
#   cluster_oidc_provider_url   string  # from module.eks
#   lb_controller_namespace     string  # default "kube-system"
#   lb_controller_sa_name       string  # default "aws-load-balancer-controller"
# ---------------------------------------------------------------------------

