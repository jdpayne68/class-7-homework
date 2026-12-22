# -------------------------------------------------------------------------------
# EC2 IAM Role - Public App
# -------------------------------------------------------------------------------

# IAM Role - Public App
resource "aws_iam_role" "public_app" {
  name               = "public-app-role-${local.name_suffix}"
  assume_role_policy = data.aws_iam_policy_document.public_app_assume_role.json
  description        = "EC2 role that reads a db secret and ships app logs to CloudWatch."

  tags = {
    Name        = "public-app-role"
    Component   = "iam"
    DataClass   = "confidential"
    AccessLevel = "read-only"
  }
}

# Trust Policy Data for Public App role
data "aws_iam_policy_document" "public_app_assume_role" {
  statement {
    effect = "Allow"
    actions = [
      "sts:AssumeRole"
    ]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# -------------------------------------------------------------------------------
# Policy Attachments - App Access
# -------------------------------------------------------------------------------

# Policy Attachment - Read DB Secret --> Public App role
resource "aws_iam_role_policy_attachment" "attach_read_db_secret" {
  role       = aws_iam_role.public_app.name
  policy_arn = aws_iam_policy.read_db_secret.arn
}

# Policy Attachment - Read DB Connection Parameters --> Public App role
resource "aws_iam_role_policy_attachment" "attach_read_db_connection_parameters" {
  role       = aws_iam_role.public_app.name
  policy_arn = aws_iam_policy.read_db_connection_parameters.arn
}

# -------------------------------------------------------------------------------
# Policy Attachments - CloudWatch Logs (EC2 App Log Shipping)
# -------------------------------------------------------------------------------
# This enables the CloudWatch Agent on EC2 to write /var/log/rdsapp.log to the
# CloudWatch Logs group: /aws/ec2/lab-rds-app (required for the lab runbook step).
#
# NOTE: If you prefer the AWS-managed policy instead, you can comment out this
# custom policy section and attach CloudWatchAgentServerPolicy.
# -------------------------------------------------------------------------------

# IAM Policy Data - Allow EC2 to write app logs to /aws/ec2/lab-rds-app
data "aws_iam_policy_document" "cw_logs_write_rdsapp" {
  statement {
    effect = "Allow"
    actions = [
      "logs:DescribeLogGroups",
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/ec2/lab-rds-app:*"
    ]
  }
}

# IAM Policy Object - Write EC2 app logs to CloudWatch Logs
resource "aws_iam_policy" "cw_logs_write_rdsapp" {
  name        = "cw-logs-write-rdsapp-${local.name_suffix}"
  path        = "/"
  description = "Allow EC2 to write app logs to CloudWatch Logs group /aws/ec2/lab-rds-app"
  policy      = data.aws_iam_policy_document.cw_logs_write_rdsapp.json

  tags = {
    Name      = "cw-logs-write-rdsapp"
    Component = "iam"
    DataClass = "confidential"
  }
}

# Policy Attachment - CloudWatch Logs write --> Public App role
resource "aws_iam_role_policy_attachment" "attach_cw_logs_write_rdsapp" {
  role       = aws_iam_role.public_app.name
  policy_arn = aws_iam_policy.cw_logs_write_rdsapp.arn
}

# -------------------------------------------------------------------------------
# Optional Alternative (Managed Policy)
# -------------------------------------------------------------------------------
# If you prefer the AWS-managed policy for CloudWatch Agent, uncomment below and
# remove (or comment out) the custom policy resources above.
# -------------------------------------------------------------------------------

# data "aws_iam_policy" "cloudwatch_agent_server" {
#   arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
# }
#
# resource "aws_iam_role_policy_attachment" "attach_cloudwatch_agent" {
#   role       = aws_iam_role.public_app.name
#   policy_arn = data.aws_iam_policy.cloudwatch_agent_server.arn
# }
