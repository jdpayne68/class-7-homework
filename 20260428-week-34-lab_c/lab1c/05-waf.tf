resource "aws_wafv2_web_acl" "waf" {
  name  = "${local.name_prefix}-waf"
  scope = "REGIONAL"
  default_action {
    allow {}
  }

  rule {
    name     = "AWSCommonRules"
    priority = 1

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "commonRules"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "RateLimitRule"
    priority = 2

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "commonRules"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "waf"
    sampled_requests_enabled   = true
  }
}

# Attach WAF to API Gateway

resource "aws_wafv2_web_acl_association" "rest_api_gateway" {
  resource_arn = aws_api_gateway_stage.prod_stage.arn
  web_acl_arn  = aws_wafv2_web_acl.waf.arn
}


# Added this section on 6/23 during class. I'm commenting it out for now.
# resource "aws_wafv2_web_acl" "cross_site_script" {
#   name  = "${local.name_prefix}-waf"
#   scope = "REGIONAL"
#   default_action {
#     allow {}
#   }

  # rule {
  #   name     = "AWSCommonRules"
  #   priority = 2

  #   override_action {
  #     none {}
  #   }

  #   statement {
  #     managed_rule_group_statement {
  #       name        = "AWSManagedRulesCommonRuleSet"
  #       vendor_name = "AWS"
  #     }
  #   }

  #   visibility_config {
  #     cloudwatch_metrics_enabled = true
  #     metric_name                = "commonRules"
  #     sampled_requests_enabled   = true
  #   }
  # }

  # rule {
  #   name     = "RateLimitRule"
  #   priority = 2

  #   override_action {
  #     none {}
  #   }

  #   statement {
  #     managed_rule_group_statement {
  #       name        = "AWSManagedRulesCommonRuleSet"
  #       vendor_name = "AWS"
  #     }
  #   }

  #   visibility_config {
  #     cloudwatch_metrics_enabled = true
  #     metric_name                = "commonRules"
  #     sampled_requests_enabled   = true
  #   }
  # }

  # visibility_config {
  #   cloudwatch_metrics_enabled = true
  #   metric_name                = "waf"
  #   sampled_requests_enabled   = true
  # }



















