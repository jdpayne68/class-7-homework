data "archive_file" "python" {
  type        = "zip"
  source_file = "${path.module}/../lambda/python/lambda_function.py"
  output_path = "${path.module}/../lambda/python/python-lambda.zip"
}

data "archive_file" "node" {
  type        = "zip"
  source_file = "${path.module}/../lambda/node/index.js"
  output_path = "${path.module}/../lambda/node/node-lambda.zip"
}

resource "aws_lambda_function" "python" {
  function_name = local.names.python_function
  description   = "Cognito-protected Python route for Lab D."

  role    = aws_iam_role.lambda_execution.arn
  runtime = "python3.12"
  handler = "lambda_function.lambda_handler"

  filename         = data.archive_file.python.output_path
  source_code_hash = data.archive_file.python.output_base64sha256

  memory_size = 128
  timeout     = 10

  depends_on = [
    aws_cloudwatch_log_group.python_lambda,
    aws_iam_role_policy_attachment.lambda_basic_execution,
  ]
}

resource "aws_lambda_function" "node" {
  function_name = local.names.node_function
  description   = "Cognito-protected Node.js route for Lab D."

  role    = aws_iam_role.lambda_execution.arn
  runtime = "nodejs24.x"
  handler = "index.handler"

  filename         = data.archive_file.node.output_path
  source_code_hash = data.archive_file.node.output_base64sha256

  memory_size = 128
  timeout     = 10

  depends_on = [
    aws_cloudwatch_log_group.node_lambda,
    aws_iam_role_policy_attachment.lambda_basic_execution,
  ]
}
