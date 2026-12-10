# ==============================================================================
# Terraform Remote State & Locking Configuration
# ==============================================================================
# Rubric: "Backend S3" - state lives in S3, not on the laptop.
#   1. Remote state: bucket devops-bootcamp-terraform-haniffkamal (created by hand
#      in the S3 console, as in the lessons), key final-project/terraform.tfstate.
#   2. Locking: S3 native lockfile (use_lockfile), no DynamoDB table needed.
# ==============================================================================

terraform {
  required_version = ">= 1.15"

  backend "s3" {
    bucket       = "devops-bootcamp-terraform-haniffkamal"
    key          = "final-project/terraform.tfstate"
    region       = "ap-southeast-1"
    use_lockfile = true
  }
}
