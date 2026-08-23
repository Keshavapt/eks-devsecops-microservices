# data.tf — non-state AWS resources that are PER deployment (not the state bucket).
# The state bucket is configured via backend.tf (derived from var.state_bucket).

# Artifact / assets bucket (e.g. product images, logs, CI artifacts).
# NOTE: this is separate from the Terraform STATE bucket (backend.tf). Keep both names unique.
resource "aws_s3_bucket" "artifacts" {
  bucket = var.artifact_bucket
}

# Versioning is now its own resource (aws_s3_bucket.versioning arg is deprecated).
resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  versioning_configuration {
    status = "Enabled"
  }
}