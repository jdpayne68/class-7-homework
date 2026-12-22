resource "aws_cloudwatch_event_rule" "analyzer_schedule" {
  name                = "${var.project_name}-analyzer-schedule"
  schedule_expression = var.analyzer_schedule_expression
}

resource "aws_cloudwatch_event_target" "analyzer" {
  rule = aws_cloudwatch_event_rule.analyzer_schedule.name
  arn  = aws_lambda_function.analyzer.arn
}

resource "aws_lambda_permission" "analyzer_eventbridge" {
  statement_id  = "AllowEventBridgeAnalyzer"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.analyzer.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.analyzer_schedule.arn
}

resource "aws_cloudwatch_event_rule" "correlation_schedule" {
  name                = "${var.project_name}-correlation-schedule"
  schedule_expression = var.correlation_schedule_expression
}

resource "aws_cloudwatch_event_target" "correlation" {
  rule  = aws_cloudwatch_event_rule.correlation_schedule.name
  arn   = aws_lambda_function.correlation.arn
  input = jsonencode({ correlation_window_minutes = 60 })
}

resource "aws_lambda_permission" "correlation_eventbridge" {
  statement_id  = "AllowEventBridgeCorrelation"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.correlation.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.correlation_schedule.arn
}

resource "aws_cloudwatch_event_rule" "finding_created" {
  name = "${var.project_name}-finding-created"

  event_pattern = jsonencode({
    source      = ["seir.waf.correlation"]
    detail-type = ["WAF Threat Finding Created"]
  })
}

resource "aws_cloudwatch_event_target" "soar" {
  rule = aws_cloudwatch_event_rule.finding_created.name
  arn  = aws_lambda_function.soar.arn
}

resource "aws_lambda_permission" "soar_eventbridge" {
  statement_id  = "AllowEventBridgeSOAR"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.soar.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.finding_created.arn
}

resource "aws_cloudwatch_event_rule" "dashboard_schedule" {
  name                = "${var.project_name}-dashboard-schedule"
  schedule_expression = var.dashboard_schedule_expression
}

resource "aws_cloudwatch_event_target" "dashboard" {
  rule  = aws_cloudwatch_event_rule.dashboard_schedule.name
  arn   = aws_lambda_function.dashboard.arn
  input = jsonencode({ report_period_hours = 24 })
}

resource "aws_lambda_permission" "dashboard_eventbridge" {
  statement_id  = "AllowEventBridgeDashboard"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.dashboard.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.dashboard_schedule.arn
}
