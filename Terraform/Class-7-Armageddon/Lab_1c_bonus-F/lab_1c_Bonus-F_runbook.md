lab_1c_Bonus-F_runbook.md
tf-apply-output

![[lab-1c-bonus-b-tf-apply-output.png]]

Verification commands (CLI) for Bonus-F

1) ALB exists and is active

      aws elbv2 describe-load-balancers \

        --names chewbacca-alb01 \

        --query "LoadBalancers[0].State.Code"

aws elbv2 describe-load-balancers \

  --names lab-1c-bonus-b-alb01 \

  --query "LoadBalancers[0].State.Code" \

![[lab-1c-bonus-b-verification-alb-exists-and-is-active-2.png]]

![[lab-1c-bonus-b-verification-alb-exists-and-is-active-1.png]]

3) HTTPS listener exists on 443

      aws elbv2 describe-listeners \

        --load-balancer-arn <ALB_ARN> \

        --query "Listeners[].Port"

aws elbv2 describe-listeners \

  --load-balancer-arn "$(aws elbv2 describe-load-balancers --names lab-1c-bonus-b-alb01 --query 'LoadBalancers[0].LoadBalancerArn' --output text)" \

  --query "Listeners[].{Port:Port,Protocol:Protocol}" \

  --output table

![[lab-1c-bonus-b-https-listener-exists-on-port-443-1.png]]

![[lab-1c-bonus-b-https-listener-exists-on-port-443-2.png]]

4) Target is healthy

      aws elbv2 describe-target-health \

        --target-group-arn <TG_ARN>

  aws elbv2 describe-target-health \

        --target-group-arn arn:aws:elasticloadbalancing:us-west-2:111122223333:targetgroup/lab-1c-bonus-b-tg01/462a96c8f88be23b

![[lab-1c-bonus-b-verification-target-is-healthy.png]]

5) WAF attached

      aws wafv2 get-web-acl-for-resource \

        --resource-arn <ALB_ARN>

aws wafv2 get-web-acl-for-resource \

  --resource-arn "$(aws elbv2 describe-load-balancers --names lab-1c-bonus-b-alb01 --query 'LoadBalancers[0].LoadBalancerArn' --output text)" \

  --region us-west-2
  
![[lab-1c-bonus-b-verification-waf-is-attached.-1png.png]]

![[lab-1c-bonus-b-verification-waf-is-attached-2.png]]

7) Alarm created (ALB 5xx)

      aws cloudwatch describe-alarms \

        --alarm-name-prefix chewbacca-alb-5xx

      aws cloudwatch describe-alarms \

        --alarm-name-prefix lab-1c-bonus-b

  --output table
![[lab-1c-bonus-b-cloudwatch-alarm-created.png]]

aws cloudwatch describe-alarms \

  --query "MetricAlarms[].AlarmName" \

  --output table

![[lab-1c-bonus-b-list-of-cloudwatch-alarms.png]]

9) Dashboard exists

      aws cloudwatch list-dashboards \

        --dashboard-name-prefix chewbacca

      aws cloudwatch list-dashboards \

        --dashboard-name-prefix lab-1c-bonus-b

![[lab-1c-bonus-b-verification-that-dashboards-exist.png]]

C) Correlation “Enterprise-style” mini-workflow (Runbook Section)
Add this to the incident runbook:

Step 1 — Confirm signal timing
  CloudWatch alarm time window: last 5–15 minutes
  Run App B1 to see error spike time bins

Step 2 — Decide: Attack vs Backend Failure
  Run WAF A1 + A6:
    If BLOCK spikes align with incident time → likely external pressure/scanning
    If WAF is quiet but app errors spike → likely backend (RDS/SG/creds)

Step 3 — If backend failure suspected
  Run App B2 and classify:
    Access denied → secrets drift / wrong password
    timeout → SG/routing/RDS down
  Then retrieve known-good values:
    Parameter Store /lab/db/*
    Secrets Manager /<prefix>/rds/mysql

Step 4 — Verify recovery
  App errors return to baseline (B1)
  WAF blocks stabilize (A6)
  Alarm returns to OK
  curl https://app.chewbacca-growl.com/list works