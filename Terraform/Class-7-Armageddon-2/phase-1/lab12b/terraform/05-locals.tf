locals {
  common_tags = {
    Project     = var.project_name
    Environment = "lab"
    ManagedBy   = "Terraform"
  }

  function_names = {
    application = "${var.project_name}-protected-api"
    analyzer    = "${var.project_name}-waf-analyzer"
    correlation = "${var.project_name}-threat-correlation"
    soar        = "${var.project_name}-soar-response"
    dashboard   = "${var.project_name}-executive-dashboard"
  }

  table_names = {
    waf_events           = "${var.project_name}-waf-events"
    correlation_findings = "${var.project_name}-waf-correlation-findings"
    security_incidents   = "${var.project_name}-security-incidents"
  }
}
