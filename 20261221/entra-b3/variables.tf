variable "tenant_id" {
  description = "Entra tenant (Class 7.5 Default Directory)"
  type        = string
  default     = "00000000-0000-0000-0000-000000000002"
}

variable "test_user_upn" {
  description = "Synthetic lab user who signs in to get an MCP access token"
  type        = string
  default     = "chewbacca@communitah.info"
}

variable "test_user_roles" {
  description = "App roles assigned to the test user. Account 1002 is deliberately NOT granted, for the negative test."
  type        = list(string)
  default     = ["fraud_investigator", "account.1001"]
}
