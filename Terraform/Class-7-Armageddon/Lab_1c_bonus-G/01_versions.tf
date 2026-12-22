terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  backend "s3" { # This is set up for remote state storage in S3, per best practices.
    bucket = "terraform-state-jdp"
    key= "terraform-state-jdp/terraform state/armageddon/lab-1c-bonus-g"
    region = "us-east-1"
    encrypt = true
  }
}
