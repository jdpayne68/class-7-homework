resource "aws_cloudwatch_log_group" "waf_logs" {
  name              = "aws-waf-logs-${var.project_name}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "application" {
  name              = "/aws/lambda/${local.function_names.application}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "analyzer" {
  name              = "/aws/lambda/${local.function_names.analyzer}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "correlation" {
  name              = "/aws/lambda/${local.function_names.correlation}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "soar" {
  name              = "/aws/lambda/${local.function_names.soar}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "dashboard" {
  name              = "/aws/lambda/${local.function_names.dashboard}"
  retention_in_days = var.log_retention_days
}
