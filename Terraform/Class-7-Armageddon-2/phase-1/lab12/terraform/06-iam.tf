data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "application" {
  name               = "${var.project_name}-application-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "application_basic" {
  role       = aws_iam_role.application.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role" "analyzer" {
  name               = "${var.project_name}-analyzer-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "analyzer_basic" {
  role       = aws_iam_role.analyzer.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy_document" "analyzer" {
  statement {
    sid       = "ReadWafLogs"
    actions   = ["logs:FilterLogEvents"]
    resources = [aws_cloudwatch_log_group.waf_logs.arn, "${aws_cloudwatch_log_group.waf_logs.arn}:*"]
  }

  statement {
    sid       = "WriteWafEvents"
    actions   = ["dynamodb:PutItem"]
    resources = [aws_dynamodb_table.waf_events.arn]
  }

  statement {
    sid       = "InvokeBedrock"
    actions   = ["bedrock:InvokeModel"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "analyzer" {
  name   = "${var.project_name}-analyzer-policy"
  role   = aws_iam_role.analyzer.id
  policy = data.aws_iam_policy_document.analyzer.json
}

resource "aws_iam_role" "correlation" {
  name               = "${var.project_name}-correlation-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "correlation_basic" {
  role       = aws_iam_role.correlation.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy_document" "correlation" {
  statement {
    sid       = "ReadWafEvents"
    actions   = ["dynamodb:Scan"]
    resources = [aws_dynamodb_table.waf_events.arn]
  }

  statement {
    sid       = "WriteCorrelationFindings"
    actions   = ["dynamodb:PutItem"]
    resources = [aws_dynamodb_table.correlation_findings.arn]
  }

  statement {
    sid       = "InvokeBedrock"
    actions   = ["bedrock:InvokeModel"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "correlation" {
  name   = "${var.project_name}-correlation-policy"
  role   = aws_iam_role.correlation.id
  policy = data.aws_iam_policy_document.correlation.json
}
