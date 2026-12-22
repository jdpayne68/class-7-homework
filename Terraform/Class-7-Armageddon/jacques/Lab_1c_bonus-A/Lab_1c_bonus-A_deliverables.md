tf-apply-output

![[lab-1c-bonus-a-tf-apply-output.png]]

1) Prove EC2 is private (no public IP)

  aws ec2 describe-instances \

  --instance-ids <INSTANCE_ID> \

  --query "Reservations[].Instances[].PublicIpAddress"

  aws ec2 describe-instances \

  --instance-ids i-071b0e8c2b6d89349 \

  --query "Reservations[].Instances[].PublicIpAddress"

Expected:

  null

![[lab-1c-bonus-a-verification-that-the-ec-2-is-private.png]]

2) Prove VPC endpoints exist

  aws ec2 describe-vpc-endpoints \

  --filters "Name=vpc-id,Values=<VPC_ID>" \

  --query "VpcEndpoints[].ServiceName"

 aws ec2 describe-vpc-endpoints \

  --filters "Name=vpc-id,Values=vpc-0d3e39cfd052ff06a" \

  --query "VpcEndpoints[].ServiceName"

Expected: list includes:

  ssm

  ec2messages

  ssmmessages

  logs

  secretsmanager

  s3

![[lab-1c-bonus-a-verification-vpc-endpoint-exists.png]]

3) Prove Session Manager path works (no SSH)

  aws ssm describe-instance-information \

  --query "InstanceInformationList[].InstanceId"

Expected: your private EC2 instance ID appears

![[lab-1c-bonus-a-session-manager-path-works-no-ssh.png]]

4) Prove the instance can read both config stores

  Run from SSM session:

  aws ssm get-parameter --name /lab/db/endpoint

  aws secretsmanager get-secret-value --secret-id <your-secret-name>

  aws ssm get-parameter --name /lab/db/endpoint

  aws secretsmanager get-secret-value --secret-id armageddon-lab-1c/rds/mysql

![[lab-1c-bonus-a-ec-2-can-read-both-config-stores 2.png]]


5) Prove CloudWatch logs delivery path is available via endpoint

  aws logs describe-log-streams \

    --log-group-name /aws/ec2/<prefix>-rds-app

aws logs describe-log-streams \

    --log-group-name /aws/ec2/lab-1c-bonus-a-rds-app

![[lab-1c-bonus-a-cloudwatch-logs-delivery-path-is-available-via-endpoint-1.png]]

![[lab-1c-bonus-a-cloudwatch-logs-delivery-path-is-available-via-endpoint-2.png]]


How this maps to “real company” practice (short, employer-credible)

  Private compute + SSM is standard in regulated orgs and mature cloud shops.

  VPC endpoints reduce exposure and dependency on NAT for AWS APIs.

  Least privilege is not optional in security interviews.

  Terraform submission mirrors how teams ship changes: PR → plan → review → apply → monitor.



