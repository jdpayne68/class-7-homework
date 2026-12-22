variable "aws_region" {
  description = "AWS Region for the Lab D deployment."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used for Lab D resource names."
  type        = string
  default     = "jacques-lab-d-cognito"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{2,39}$", var.project_name))
    error_message = "project_name must contain 3-40 lowercase letters, numbers, or hyphens."
  }
}

variable "environment" {
  description = "Environment tag."
  type        = string
  default     = "lab"
}

variable "stage_name" {
  description = "API Gateway stage name."
  type        = string
  default     = "prod"
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period."
  type        = number
  default     = 7
}

variable "waf_rate_limit" {
  description = "Maximum requests per WAF rate-evaluation window for a single source IP."
  type        = number
  default     = 100

  validation {
    condition     = var.waf_rate_limit >= 10
    error_message = "waf_rate_limit must be at least 10."
  }
}

variable "additional_tags" {
  description = "Additional tags applied through the AWS provider."
  type        = map(string)
  default     = {}
}
