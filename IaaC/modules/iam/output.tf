# =============================================================================
#  MODULE: iam — outputs (CONFIG GUIDE — expose these for other modules)
# =============================================================================
#  These outputs let root main.tf pass values into module.eks / module.alb.

output "cluster_role_arn" {
  value = aws_iam_role.cluster.arn
}

output "node_role_arn" {
  value = aws_iam_role.node.arn
}

output "node_instance_profile" {
  value = aws_iam_instance_profile.node_profile.name
}
#
# (if ALB IRSA role lives here) output "lb_controller_role_arn"
# ---------------------------------------------------------------------------
