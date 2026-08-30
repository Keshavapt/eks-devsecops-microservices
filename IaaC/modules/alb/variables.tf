# =============================================================================
#  MODULE: alb — input variables (used by the IRSA role above)
# =============================================================================
variable "prefix" {
  type = string
}

variable "environment" {
  type = string
}

# --- for IRSA trust policy (the OIDC provider) ----------------
variable "eks_oidc_provider_arn" {
  description = "EKS cluster OIDC provider ARN (from module.eks.oidc_provider_arn)"
  type        = string
}

variable "eks_oidc_provider_url" {
  description = "EKS cluster OIDC provider issuer URL WITHOUT https:// (from module.eks.oidc_provider_url)"
  type        = string
}

variable "lb_controller_namespace" {
  description = "Namespace where the Load Balancer Controller is deployed"
  type        = string
  default     = "kube-system"
}

variable "lb_controller_sa_name" {
  description = "ServiceAccount name the LBC uses"
  type        = string
  default     = "aws-load-balancer-controller"
}

# --- for the ALB resources themselves (used when we add them in Stage 3) ---
# variable "vpc_id"              { type = string }
# variable "public_subnet_ids"   { type = list(string) }
# variable "frontend_https_cidr" { type = list(string); default = ["0.0.0.0/0"] }
# ---------------------------------------------------------------------------
