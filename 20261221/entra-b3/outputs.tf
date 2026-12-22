# Values for the B3 deploy (MCP_ISSUER, MCP_JWKS_URL, MCP_AUDIENCE). None are secrets.
output "mcp_issuer" {
  value = "https://login.microsoftonline.com/${var.tenant_id}/v2.0"
}

output "mcp_jwks_url" {
  value = "https://login.microsoftonline.com/${var.tenant_id}/discovery/v2.0/keys"
}

output "mcp_audience" {
  description = "v2 access tokens carry the API's client ID as aud"
  value       = azuread_application.mcp_api.client_id
}

output "test_client_id" {
  value = azuread_application.test_client.client_id
}

output "token_scope" {
  value = "api://${azuread_application.mcp_api.client_id}/banking:read"
}
