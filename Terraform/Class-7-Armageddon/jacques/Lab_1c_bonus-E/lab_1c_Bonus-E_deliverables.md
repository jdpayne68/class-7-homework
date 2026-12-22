Output:

![alt text](lab-1c-bonus-e-tf-output-1.png) ![alt text](lab-1c-bonus-e-tf-output-2.png)

Student verification (CLI)

A) Confirm WAF logging is enabled (authoritative)
aws wafv2 get-logging-configuration \
  --resource-arn "arn:aws:wafv2:us-west-2:111122223333:regional/webacl/lab-1c-bonus-e-waf01/1d02fd8c-2ffa-4895-9b0d-6e154a1732da" \
  --region us-west-2

Expected: LogDestinationConfigs contains exactly one destination.

![alt text](lab-1c-bonus-e-verification-that-waf-logging-is-enabled.png)

To procure the ALB Arn run:
aws elbv2 describe-load-balancers \
  --query "LoadBalancers[].{Name:LoadBalancerName,Arn:LoadBalancerArn}" \
  --output table \
  --region us-west-2

![alt text](lab-1c-bonus-e-procure-the-alb-arn.png)

To procure the Web ACL Arn run:
aws wafv2 get-web-acl-for-resource \
  --resource-arn "arn:aws:elasticloadbalancing:us-west-2:111122223333:loadbalancer/app/lab-1c-bonus-e-alb01/df99ee3e088c8dd5" \
  --region us-west-2 \
  --query "WebACL.ARN" \
  --output text

![alt text](lab-1c-bonus-e-procure-the-web-acl-arn.png)

B) Generate traffic (hits + blocks)
  curl -I https://chewbacca-growl.com/
  curl -I https://app.chewbacca-growl.com/

 curl -I https://tko-armageddon.click
  curl -I https://app.tko-armageddon.click

![alt text](lab-1c-bonus-e-generate-traffic.png)

C1) If CloudWatch Logs destination

  aws logs describe-log-streams \
  --log-group-name aws-waf-logs-<project>-webacl01 \
  --order-by LastEventTime --descending

Then pull recent events:
  aws logs filter-log-events \
  --log-group-name aws-waf-logs-<project>-webacl01 \
  --max-items 20

  aws logs describe-log-streams \
  --log-group-name aws-waf-logs-<project>-webacl01 \
  --order-by LastEventTime --descending

Then pull recent events:
  aws logs filter-log-events \
  --log-group-name aws-waf-logs-<project>-webacl01 \
  --max-items 20

C2) If S3 destination
  aws s3 ls s3://aws-waf-logs-<project>-<account_id>/ --recursive | head

C3) If Firehose destination
  aws firehose describe-delivery-stream \
  --delivery-stream-name aws-waf-logs-<project>-firehose01 \
  --query "DeliveryStreamDescription.DeliveryStreamStatus"

And confirm objects land:
  aws s3 ls s3://<firehose_dest_bucket>/waf-logs/ --recursive | head

aws firehose describe-delivery-stream \
  --delivery-stream-name "aws-waf-logs-lab-1c-bonus-e-firehose01" \
  --region us-west-2 \
  --query "DeliveryStreamDescription.DeliveryStreamStatus" \
  --output text

![alt text](lab-1c-bonus-e-confirmation-that-the-firehouse-delivery-stream-is-active.png)

And confirm objects land:
   aws s3 ls s3://lab-1c-bonus-e-waf-firehose-dest-111122223333/waf-logs/ --recursive | head

![alt text](lab-1c-bonus-e-confirmation-that-the-firehouse-delivery-stream-objects-are-landing.png)

aws s3 ls s3://lab-1c-bonus-e-waf-firehose-dest-111122223333/waf-logs/ --recursive | sed -n '1,10p'

![alt text](lab-1c-bonus-e-list-of-the-first-10-waf-log-objects.png)

5) Why this makes incident response “real”

Now you can answer questions like:
  “Are 5xx caused by attackers or backend failure?”
  “Do we see WAF blocks spike before ALB 5xx?”
  “What paths / IPs are hammering the app?”
  “Is it one client, one ASN, one country, or broad?”
  “Did WAF mitigate, or are we failing downstream?”

This is precisely why WAF logging destinations include CloudWatch Logs (fast search) and S3/Firehose (archive/SIEM pipeline)
