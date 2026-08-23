# backend.tf — S3 remote state + locking.
# (Note: this was previously inline in provider.tf — separated for clarity.)
#
# The bucket referenced by var.state_bucket must be created manually first.
# Only once the bucket exists, enable this by ensuring provider.tf still loads
# it and run:  terraform init -migrate-state

terraform {
  backend "s3" {
    bucket       = var.state_bucket
    key          = "three-tier/${var.environment}/terraform.tfstate"
    region       = var.aws_region
    use_lockfile = true
    encrypt      = true
  }
}
