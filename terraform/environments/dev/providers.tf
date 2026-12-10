
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "EcoTrack"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}
