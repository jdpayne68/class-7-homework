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

  statement {
    sid       = "PublishFindingEvent"
    actions   = ["events:PutEvents"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "correlation" {
  name   = "${var.project_name}-correlation-policy"
  role   = aws_iam_role.correlation.id
  policy = data.aws_iam_policy_document.correlation.json
}

resource "aws_iam_role" "soar" {
  name               = "${var.project_name}-soar-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "soar_basic" {
  role       = aws_iam_role.soar.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy_document" "soar" {
  statement {
    sid       = "ReadAndUpdateFinding"
    actions   = ["dynamodb:GetItem", "dynamodb:UpdateItem"]
    resources = [aws_dynamodb_table.correlation_findings.arn]
  }

  statement {
    sid       = "CreateIncident"
    actions   = ["dynamodb:PutItem"]
    resources = [aws_dynamodb_table.security_incidents.arn]
  }

  statement {
    sid       = "PublishAlert"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.security_alerts.arn]
  }

  statement {
    sid       = "InvokeBedrock"
    actions   = ["bedrock:InvokeModel"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "soar" {
  name   = "${var.project_name}-soar-policy"
  role   = aws_iam_role.soar.id
  policy = data.aws_iam_policy_document.soar.json
}

resource "aws_iam_role" "dashboard" {
  name               = "${var.project_name}-dashboard-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "dashboard_basic" {
  role       = aws_iam_role.dashboard.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy_document" "dashboard" {
  statement {
    sid     = "ReadSecurityData"
    actions = ["dynamodb:Scan"]
    resources = [
      aws_dynamodb_table.waf_events.arn,
      aws_dynamodb_table.correlation_findings.arn,
      aws_dynamodb_table.security_incidents.arn,
    ]
  }

  statement {
    sid       = "WriteExecutiveReports"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.reports.arn}/executive-reports/*"]
  }

  statement {
    sid       = "InvokeBedrock"
    actions   = ["bedrock:InvokeModel"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "dashboard" {
  name   = "${var.project_name}-dashboard-policy"
  role   = aws_iam_role.dashboard.id
  policy = data.aws_iam_policy_document.dashboard.json
}
