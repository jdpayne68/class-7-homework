Output:

![alt text](lab-1c-bonus-c-tf-apply-output-1.png) ![alt text](lab-1c-bonus-c-tf-apply-output-2.png)

Student verification (CLI)

1) Confirm hosted zone exists (if managed)
  aws route53 list-hosted-zones-by-name \
    --dns-name tko-armageddon.click \
    --query "HostedZones[].Id"

![alt text](lab-1c-bonus-c-verification-that-hosted-zone-exists.png)

2) Confirm app record exists
  aws route53 list-resource-record-sets \
  --hosted-zone-id <ZONE_ID> \
  --query "ResourceRecordSets[?Name=='app.tko-armageddon.click.']"

  aws route53 list-resource-record-sets \
  --hosted-zone-id Z01250383GG4VXDAG9O0P\
  --query "ResourceRecordSets[?Name=='app.tko-armageddon.click.']"

![alt text](lab-1c-bonus-c-verification-that-app-record-exists.png)

3) Confirm certificate issued
  aws acm describe-certificate \
  --certificate-arn <CERT_ARN> \
  --query "Certificate.Status"

aws acm describe-certificate \
  --certificate-arn arn:aws:acm:us-west-2:111122223333:certificate/4ff10d1b-b358-4aff-b969-986c58b0db22
  --query "Certificate.Status"

![alt text](lab-1c-bonus-c-certificate-arn-output-1.png)

Expected: ISSUED

![alt text](lab-1c-bonus-c-confimation-that-certificate-issued.png)

4) Confirm HTTPS works
  curl -I https://app.tko-armageddon.click

Expected: HTTP/1.1 200 (or 301 then 200 depending on your app)
![alt text](lab-1c-bonus-c-confirmation-that-https-works.png)

What YOU must understand (career point)

This is exactly how companies do it:

  DNS points to ingress
  TLS via ACM
  ALB handles secure public entry
  private compute does the work
  WAF + alarms defend and alert

When students can Terraform this, they’re doing real cloud engineering.