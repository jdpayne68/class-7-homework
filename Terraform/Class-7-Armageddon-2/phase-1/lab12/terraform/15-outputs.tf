output "api_invoke_url" {
  description = "Protected API endpoint"
  value       = "${aws_api_gateway_stage.prod.invoke_url}/analyze"
}

output "waf_web_acl_arn" {
  value = aws_wafv2_web_acl.api.arn
}

output "waf_events_table" {
  value = aws_dynamodb_table.waf_events.name
}

output "correlation_findings_table" {
  value = aws_dynamodb_table.correlation_findings.name
}
