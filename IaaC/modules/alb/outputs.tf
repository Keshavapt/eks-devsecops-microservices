# =============================================================================
#  MODULE: alb — outputs
# =============================================================================
output "lb_controller_role_arn" {
  description = "IRSA role ARN for the AWS Load Balancer Controller (used by Helm install / ServiceAccount)"
  value       = aws_iam_role.lb_controller.arn
}

output "lb_controller_trust_policy" {
  value = data.aws_iam_policy_document.lb_controller_trust.json
}

# --- to be added when the ALB resources themselves are created (Stage 3) ---
# output "alb_dns_name"           { value = aws_lb.<x>.dns_name }
# output "alb_zone_id"            { value = aws_lb.<x>.zone_id }
# output "alb_target_group_arn"   { value = aws_lb_target_group.<x>.arn }
# output "alb_security_group_id"  { value = aws_security_group.<x>.id }
# ---------------------------------------------------------------------------