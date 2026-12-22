locals {
  name_prefix = "${var-project_name}-${var-env}"
  instance_type = {
    dev  = "t2.micro"
    test = "t2.medium"
    prod = "t2.large"
  }

  managed_by = {
    ManagedBy   = "Terraform"
    merged_tags = merge(local.managed_by, var.common_tags)
  }
}