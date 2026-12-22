output "aws_account_id" {
  description = "AWS account receiving the Lab D deployment."
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "AWS Region receiving the Lab D deployment."
  value       = data.aws_region.current.region
}

output "api_base_url" {
  description = "Base URL for the Cognito-protected REST API."
  value       = aws_api_gateway_stage.prod.invoke_url
}

output "python_api_url" {
  description = "Cognito-protected Python route."
  value       = "${aws_api_gateway_stage.prod.invoke_url}/python?name=Batman"
}

output "node_api_url" {
  description = "Cognito-protected Node.js route."
  value       = "${aws_api_gateway_stage.prod.invoke_url}/node?name=Batman"
}

output "cognito_user_pool_id" {
  description = "Cognito user-pool ID used by the helper scripts."
  value       = aws_cognito_user_pool.main.id
}

output "cognito_user_pool_client_id" {
  description = "Public Cognito app-client identifier. The client has no secret."
  value       = aws_cognito_user_pool_client.main.id
}

output "cognito_authorizer_id" {
  description = "API Gateway Cognito authorizer ID."
  value       = aws_api_gateway_authorizer.cognito.id
}

output "waf_web_acl_arn" {
  description = "ARN of the regional Web ACL."
  value       = aws_wafv2_web_acl.main.arn
}

output "lambda_log_groups" {
  description = "Lambda log groups used for validation."
  value = {
    node   = aws_cloudwatch_log_group.node_lambda.name
    python = aws_cloudwatch_log_group.python_lambda.name
  }
}

output "waf_log_group" {
  description = "WAF log group with Authorization headers redacted."
  value       = aws_cloudwatch_log_group.waf.name
}

output "project_name" {
  description = "Project name used by the helper scripts."
  value       = var.project_name
}
