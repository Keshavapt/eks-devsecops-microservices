# =============================================================================
#  MODULE: data — input variables (CONFIG GUIDE)
# =============================================================================
# variable "environment" {
#   type = string          # dev -> single-AZ/small classes; prod -> Multi-AZ
# }
# variable "private_subnet_ids" {
#   type = list(string)    # <- module.vpc.private_subnet_ids
# }
# variable "node_security_group_id" {
#   type = string          # <- module.eks node SG; allowed to reach DBs
# }
# variable "db_instance_class" {
#   type    = string
#   default = "db.t3.micro"
# }
# variable "multi_az" {
#   type    = bool
#   default = false        # TRUE for prod
# }
# variable "db_name" {
#   type = string
# }
# variable "db_username" {
#   type = string
# }
# # db_password: prefer resource "random_password" + Secrets Manager, NOT a plain var
# variable "redis_node_type" {
#   type    = string
#   default = "cache.t3.micro"
# }
# variable "db_backup_retention" {
#   type    = number
#   default = 0            # >0 for prod
# }
# ---------------------------------------------------------------------------