# backend.tf — S3 remote state + locking (PARTIAL CONFIGURATION).
#
# Backend blocks may NOT reference variables (resolved before var evaluation),
# so concrete values live in per-environment files instead:
#
#   environments/dev.backend.hcl    -> terraform init -backend-config=environments/dev.backend.hcl
#   environments/prod.backend.hcl   -> same with prod values
#
# Bucket must pre-exist (bootstrap problem): kpt-devvpc (dev) / kpt-devvpc-prod (prod).
# Locking uses the S3-native lockfile (use_lockfile); DynamoDB locking is deprecated.

terraform {
  backend "s3" {
    encrypt = true
  }
}
