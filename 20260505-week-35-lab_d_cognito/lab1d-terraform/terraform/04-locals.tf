locals {
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Lab         = "D-Cognito"
      Owner       = "Jacques-Payne"
    },
    var.additional_tags,
  )

  names = {
    api                = "${var.project_name}-api"
    cognito_app_client = "${var.project_name}-app-client"
    cognito_user_pool  = "${var.project_name}-user-pool"
    lambda_role        = "${var.project_name}-lambda-role"
    node_function      = "${var.project_name}-node"
    python_function    = "${var.project_name}-python"
    waf                = "${var.project_name}-waf"
    waf_log_group      = "aws-waf-logs-${var.project_name}"
  }
}
