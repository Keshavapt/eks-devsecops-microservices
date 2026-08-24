# PROD environment backend values (us-west-2) — used only after dev proves the stack
# TODO(create-before-use): bucket kpt-devvpc-prod must exist in us-west-2 first
bucket       = "kpt-devvpc-prod"
key          = "three-tier/prod/terraform.tfstate"
region       = "us-west-2"
use_lockfile = true
