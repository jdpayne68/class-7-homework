data "archive_file" "application" {
  type        = "zip"
  source_file = "${path.module}/../code/protected_api_handler.py"
  output_path = "${path.module}/../build/protected-api.zip"
}

resource "aws_lambda_function" "application" {
  function_name = local.function_names.application
  description   = "Small API Lambda protected by API Gateway and AWS WAF"
  role          = aws_iam_role.application.arn
  runtime       = "python3.12"
  handler       = "protected_api_handler.lambda_handler"
  filename      = data.archive_file.application.output_path

  source_code_hash = data.archive_file.application.output_base64sha256
  memory_size      = 256
  timeout          = 10

  depends_on = [
    aws_cloudwatch_log_group.application,
    aws_iam_role_policy_attachment.application_basic,
  ]
}

data "archive_file" "analyzer" {
  type        = "zip"
  source_file = "${path.module}/../code/waf_bedrock_analyzer.py"
  output_path = "${path.module}/../build/waf-analyzer.zip"
}

resource "aws_lambda_function" "analyzer" {
  function_name = local.function_names.analyzer
  description   = "Reads recent WAF logs, stores normalized events, and requests a Bedrock summary"
  role          = aws_iam_role.analyzer.arn
  runtime       = "python3.12"
  handler       = "waf_bedrock_analyzer.lambda_handler"
  filename      = data.archive_file.analyzer.output_path

  source_code_hash = data.archive_file.analyzer.output_base64sha256
  memory_size      = 512
  timeout          = 60

  environment {
    variables = {
      WAF_LOG_GROUP    = aws_cloudwatch_log_group.waf_logs.name
      DYNAMODB_TABLE   = aws_dynamodb_table.waf_events.name
      BEDROCK_MODEL_ID = var.bedrock_model_id
      LOOKBACK_MINUTES = "10"
      MAX_LOG_EVENTS   = "25"
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.analyzer,
    aws_iam_role_policy_attachment.analyzer_basic,
    aws_iam_role_policy.analyzer,
  ]
}

data "archive_file" "correlation" {
  type        = "zip"
  source_file = "${path.module}/../code/waf_threat_correlation_agent.py"
  output_path = "${path.module}/../build/threat-correlation.zip"
}

resource "aws_lambda_function" "correlation" {
  function_name = local.function_names.correlation
  description   = "Correlates stored WAF telemetry into deterministic security findings"
  role          = aws_iam_role.correlation.arn
  runtime       = "python3.12"
  handler       = "waf_threat_correlation_agent.lambda_handler"
  filename      = data.archive_file.correlation.output_path

  source_code_hash = data.archive_file.correlation.output_base64sha256
  memory_size      = 512
  timeout          = 120

  environment {
    variables = {
      WAF_EVENTS_TABLE           = aws_dynamodb_table.waf_events.name
      CORRELATION_FINDINGS_TABLE = aws_dynamodb_table.correlation_findings.name
      BEDROCK_MODEL_ID           = var.bedrock_model_id
      CORRELATION_WINDOW_MINUTES = "60"
      MINIMUM_EVENT_COUNT        = "3"
      MAX_EVENTS                 = "500"
      ADMIN_URI_KEYWORDS         = "admin,login,signin,auth,token,cognito"
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.correlation,
    aws_iam_role_policy_attachment.correlation_basic,
    aws_iam_role_policy.correlation,
  ]
}

data "archive_file" "soar" {
  type        = "zip"
  source_file = "${path.module}/../code/soar_response_agent.py"
  output_path = "${path.module}/../build/soar-response.zip"
}

resource "aws_lambda_function" "soar" {
  function_name = local.function_names.soar
  description   = "Creates idempotent incident records and sends analyst notifications"
  role          = aws_iam_role.soar.arn
  runtime       = "python3.12"
  handler       = "soar_response_agent.lambda_handler"
  filename      = data.archive_file.soar.output_path

  source_code_hash = data.archive_file.soar.output_base64sha256
  memory_size      = 512
  timeout          = 120

  environment {
    variables = {
      CORRELATION_FINDINGS_TABLE = aws_dynamodb_table.correlation_findings.name
      SECURITY_INCIDENTS_TABLE   = aws_dynamodb_table.security_incidents.name
      SNS_TOPIC_ARN              = aws_sns_topic.security_alerts.arn
      BEDROCK_MODEL_ID           = var.bedrock_model_id
      ENABLE_BEDROCK             = tostring(var.enable_bedrock)
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.soar,
    aws_iam_role_policy_attachment.soar_basic,
    aws_iam_role_policy.soar,
  ]
}

data "archive_file" "dashboard" {
  type        = "zip"
  source_file = "${path.module}/../code/executive_dashboard_agent.py"
  output_path = "${path.module}/../build/executive-dashboard.zip"
}

resource "aws_lambda_layer_version" "reportlab" {
  layer_name          = "${var.project_name}-reportlab"
  description         = "ReportLab dependency for the executive dashboard Lambda"
  filename            = "${path.module}/../build/reportlab-layer.zip"
  compatible_runtimes = ["python3.12"]
}

resource "aws_lambda_function" "dashboard" {
  function_name = local.function_names.dashboard
  description   = "Builds synchronized executive PDF and JSON security reports"
  role          = aws_iam_role.dashboard.arn
  runtime       = "python3.12"
  handler       = "executive_dashboard_agent.lambda_handler"
  filename      = data.archive_file.dashboard.output_path

  source_code_hash = data.archive_file.dashboard.output_base64sha256
  memory_size      = 1024
  timeout          = 120
  layers           = [aws_lambda_layer_version.reportlab.arn]

  ephemeral_storage {
    size = 512
  }

  environment {
    variables = {
      WAF_EVENTS_TABLE           = aws_dynamodb_table.waf_events.name
      CORRELATION_FINDINGS_TABLE = aws_dynamodb_table.correlation_findings.name
      SECURITY_INCIDENTS_TABLE   = aws_dynamodb_table.security_incidents.name
      REPORT_BUCKET              = aws_s3_bucket.reports.id
      REPORT_PREFIX              = "executive-reports"
      BEDROCK_MODEL_ID           = var.bedrock_model_id
      ENABLE_BEDROCK             = tostring(var.enable_bedrock)
      REPORT_PERIOD_HOURS        = "24"
      MAX_ITEMS_PER_TABLE        = "5000"
      ORGANIZATION_NAME          = var.organization_name
      REPORT_TITLE               = var.report_title
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.dashboard,
    aws_iam_role_policy_attachment.dashboard_basic,
    aws_iam_role_policy.dashboard,
  ]
}
