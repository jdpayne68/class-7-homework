resource "aws_cloudwatch_log_group" "python_lambda" {
  name              = "/aws/lambda/${local.names.python_function}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "node_lambda" {
  name              = "/aws/lambda/${local.names.node_function}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "waf" {
  name              = local.names.waf_log_group
  retention_in_days = var.log_retention_days
}
