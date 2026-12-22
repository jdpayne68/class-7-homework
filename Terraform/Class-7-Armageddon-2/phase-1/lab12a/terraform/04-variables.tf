variable "aws_region" {
  description = "AWS Region used for the lab"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Unique prefix used for resources in this independently deployable lab"
  type        = string
  default     = "armageddon-lab12a"
}

variable "bedrock_model_id" {
  description = "Enabled Amazon Bedrock model or inference profile ID"
  type        = string
  default     = "anthropic.claude-3-haiku-20240307-v1:0"
}

variable "enable_bedrock" {
  description = "Whether the SOAR and dashboard agents should invoke Bedrock"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period"
  type        = number
  default     = 7
}

variable "analyzer_schedule_expression" {
  description = "EventBridge schedule for the WAF analyzer"
  type        = string
  default     = "rate(5 minutes)"
}

variable "correlation_schedule_expression" {
  description = "EventBridge schedule for threat correlation"
  type        = string
  default     = "rate(10 minutes)"
}

variable "notification_email" {
  description = "Optional email endpoint for SNS notifications"
  type        = string
  default     = ""
}
