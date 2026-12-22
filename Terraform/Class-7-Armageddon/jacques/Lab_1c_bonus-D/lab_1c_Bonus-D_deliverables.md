output:

![[lab-1c-bonus-d-tf-output-1.png]]

![[lab-1c-bonus-d-tf-output-2.png]]

Student verification (CLI) — DNS + Logs

aws sts get-caller-identity --output table

1) Verify apex record exists

  aws route53 list-resource-record-sets \

    --hosted-zone-id <ZONE_ID> \

    --query "ResourceRecordSets[?Name=='chewbacca-growl.com.']"

HZ_ID="Z01250383GG4VXDAG9O0P"

aws route53 list-resource-record-sets \

  --hosted-zone-id "$HZ_ID" \

  --query "ResourceRecordSets[?Name=='tko-armageddon.click.']" \

  --output table

![[lab-1c-bonus-d-verification-apex-record-exists.png]]

tko-armageddon.click

2) Verify ALB logging is enabled

  aws elbv2 describe-load-balancers \

    --names chewbacca-alb01 \

    --query "LoadBalancers[0].LoadBalancerArn"

Then:

  aws elbv2 describe-load-balancer-attributes \

  --load-balancer-arn <ALB_ARN>

  Expected attributes include:

  access_logs.s3.enabled = true

  access_logs.s3.bucket = your bucket

  access_logs.s3.prefix = your prefix

aws elbv2 describe-load-balancers \

  --region us-west-2 \

  --names lab-1c-bonus-d-alb01 \

  --query "LoadBalancers[0].LoadBalancerArn" \

  --output text

![[lab-1c-bonus-d-verification-alb-logging-is-enabled.png]]

Then:

  aws elbv2 describe-load-balancer-attributes \

  --load-balancer-arn <ALB_ARN>

aws elbv2 describe-load-balancer-attributes \

  --load-balancer-arn arn:aws:elasticloadbalancing:us-west-2:111122223333:loadbalancer/app/lab-1c-bonus-d-alb01/50c89b5236c3560b

![[lab-1c-bonus-d-alb-atributes.png]]

3) Generate some traffic

  curl -I [https://chewbacca-growl.com](https://chewbacca-growl.com)

  curl -I [https://app.chewbacca-growl.com](https://app.chewbacca-growl.com)

  curl -I [https://tko-armageddon.click](https://tko-armageddon.click)

  curl -I [https://app.tko-armageddon.click](https://app.tko-armageddon.click)

![[lab-1c-bonus-d-web-traffic-to-alb.png]]

4) Verify logs arrived in S3 (may take a few minutes)

aws s3 ls s3://<BUCKET_NAME>/<PREFIX>/AWSLogs/<ACCOUNT_ID>/elasticloadbalancing/ --recursive | head

aws s3 ls "s3://lab-1c-bonus-d-alb-logs-111122223333/alb-access-logs/AWSLogs/111122223333/elasticloadbalancing/" --recursive | head

![[lab-1c-bonus-d-verification-logs-arrived-in-s3.png]]


Note: The "[Errno 32] Broken pipe ... BrokenPipeError" happens because head closes the pipe after it prints 10 lines, and the AWS CLI (Python) complains when it tries to keep writing.

Why this matters to YOU (career-critical point)

This is incident response fuel:

  Access logs tell you:

    client IPs

    paths

    response codes

    target behavior

    latency

Combined with WAF logs/metrics and ALB 5xx alarms, you can do real triage:

  “Is it attackers, misroutes, or downstream failure?”