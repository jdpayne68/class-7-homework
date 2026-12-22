# CloudWatch Alarm - Public App to MySQL Connection Failure
# Metric
resource "aws_cloudwatch_log_metric_filter" "public_app_to_lab_mysql_connection_failure" {
  name           = "public-app-to-lab-mysql-connection-failure"
  log_group_name = aws_cloudwatch_log_group.vpc_flow_log.name

  pattern = <<PATTERN
  [version, account_id, interface_id, srcaddr, dstaddr, srcport, dstport="3306", protocol, packets, bytes, start, end, action="REJECT", log_status]
  PATTERN 
  metric_transformation {
    name      = "PublicAppToLabMySqlConnectionFailure"
    namespace = "Custom/VPC"
    value     = "1"
  }
}
# Alarm
resource "aws_cloudwatch_metric_alarm" "public_app_to_lab_mysql_connection_failure" {
  alarm_name          = "public-app-to-lab-mysql-connection-failure"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "PublicAppToLabMySqlConnectionFailure"
  namespace           = "Custom/VPC"
  statistic           = "Sum"

  period             = 120
  evaluation_periods = 1
  threshold          = 6

  treat_missing_data = "notBreaching" # for event-style “reject observed” signal
  alarm_actions      = [aws_sns_topic.app_to_rds_connection_failure_alert.arn]

  alarm_description = "Evidence alarm: >6 REJECTs to dstport 3306 seen in VPC Flow Logs over 2 minutes."
}

# CloudWatch Alarm - LabMySQL Auth Failure
# Metric
resource "aws_cloudwatch_log_metric_filter" "lab_mysql_auth_failure" {
  name           = "lab-mysql-auth-failure"
  log_group_name = "/aws/rds/instance/${aws_db_instance.lab_mysql.identifier}/error" # RDS creates and manages this log group, so use a direct string reference (or a data source), not a Terraform resource.

  pattern = "Access denied for user"
  metric_transformation {
    name      = "MySQLAuthFailure"
    namespace = "Custom/RDS"
    value     = "1"
  }
}
# Alarm
resource "aws_cloudwatch_metric_alarm" "alarm_lab_mysql_auth_failure" {
  alarm_name          = "alarm-lab-mysql-auth-failure"
  comparison_operator = "GreaterThanThreshold"

  metric_name = "MySQLAuthFailure"
  namespace   = "Custom/RDS"
  statistic   = "Sum"

  period             = 120
  evaluation_periods = 1
  threshold          = 6
  treat_missing_data = "notBreaching"

  alarm_description = "Triggers when RDS error logs contain >6 'Access denied for user' events in a 2-minute window."
  alarm_actions     = [aws_sns_topic.lab_mysql_auth_failure_alert.arn]

  tags = {
    Name        = "alarm-lab-mysql-auth-failures"
    App         = "${local.application}"
    Environment = "${local.environment}"
    Component   = "alarm-db"
    Scope       = "monitoring-login"
    Severity    = "medium"
  }
}
