# CWL Group - VPC Traffic
resource "aws_cloudwatch_log_group" "vpc_flow_log" {
  name = "vpc-flow-log-${local.name_suffix}"

  tags = {
    Name        = "vpc-flow-log"
    App         = "${local.application}"
    Environment = "${local.environment}"
    Component   = "logs-vpc"
    Scope       = "logging-conectivity"
    DataClass   = "confidential"
  }
}

# CWL Group - EC2 App Logs (for runbook: /aws/ec2/lab-rds-app)
resource "aws_cloudwatch_log_group" "lab_rds_app" {
  name              = "/aws/ec2/lab-rds-app"
  retention_in_days = 7

  tags = {
    Name        = "lab-rds-app"
    App         = "${local.application}"
    Environment = "${local.environment}"
    Component   = "logs-ec2"
    Scope       = "logging-application"
    DataClass   = "confidential"
  }
}

