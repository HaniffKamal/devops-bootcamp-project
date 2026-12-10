# ==============================================================================
# Container Registry: private ECR devops-bootcamp/final-project-haniffkamal
# ==============================================================================
# The controller builds and pushes here; the web server pulls with its IAM role
# ("Imej dibina dan ditolak ke private ECR, IAM role pada instance").
# ==============================================================================

resource "aws_ecr_repository" "app" {
  name         = "devops-bootcamp/final-project-haniffkamal"
  force_delete = true # lets terraform destroy remove it even when it holds images
}
