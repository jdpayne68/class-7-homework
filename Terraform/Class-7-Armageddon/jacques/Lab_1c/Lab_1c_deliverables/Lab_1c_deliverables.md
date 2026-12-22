# Lab-1c_deliverables

Terraform plan output:

terraform plan -out=tfplan    
terraform show tfplan
terraform show -json tfplan

![alt text](lab-1c-json-tfplan.png)

Terraform apply output:

![alt text](lab-1c-terraform-apply-output.png)

 7. Technical Verification Using AWS CLI (Required)
You must verify everything via CLI — not screenshots alone. What? You think this is easy?
 
7.1 Verify Parameter Store Values
 
    aws ssm get-parameters \
      --names /lab/db/endpoint /lab/db/port /lab/db/name \
      --with-decryption
 
aws ssm get-parameters \
   --names lab/db/endpoint /lab/db/port/lab/db/name
   --with-decryption
 
One per line:
aws ssm get-parameters \
  --names \
    /lab/db/endpoint \
    /lab/db/port \
    /lab/db/name \
  --with-decryption
 
Bonus:
To see everything that exists under a path: 
 
aws ssm get-parameters-by-path --path /lab/db/--recursive --with-decryption
 
 
Expected:
  Parameter names returned
  Correct DB endpoint and port
 
![alt text](lab-1c-verification-of-parameter-store-values.png)

7.2 Verify Secrets Manager Value
  
aws secretsmanager get-secret-value \
  --secret-id "armageddon-lab-1c/rds/mysql"

![alt text](lab-1c-verification-of-secrets-manager-values.png)

For a cleaner output:
 
aws secretsmanager get-secret-value \
  --secret-id "armageddon-lab-1c/rds/mysql" \
  --query SecretString \
  --output text | jq .

Expected:
  JSON output
  Fields: 
    username 
    password 
    host 
    port

![alt text](lab-1c-verification-of-secrets-manager-values-clean.png)

7.3 Verify EC2 Can Read Both Systems
From EC2:
 
    aws ssm get-parameter --name /lab/db/endpoint
    aws secretsmanager get-secret-value \
    --secret-id "armageddon-lab-1c/rds/mysql"
 
Expected:
  Both commands succeed
  No AccessDeniedException
  
![alt text](<lab-1c-verification-ec1-can-read-both systems.png>)

7.4 Verify CloudWatch Log Group Exists
    
    aws logs describe-log-groups \
      --log-group-name-prefix /aws/ec2/armageddon-lab-1c-rds-app
 
Expected:
  Log group present

![alt text](lab-1c-verification-cloudwatch-log-group-exists.png)

7.5 Verify DB Failure Logs Appear
Simulate failure (examples):
  1) Stop RDS
    or
  2) Change DB password in Secrets Manager without updating DB
    or
 3) Block SG temporarily
 
Then check logs:
 
    aws logs filter-log-events \
      --log-group-name /aws/ec2/armageddon-lab-1c-rds-app \
      --filter-pattern "OperationalError"
 
Expected:
  Explicit DB connection failure messages
 
![alt text](lab-1c-db-connection-failure-messages.png)

 
7.6 Verify CloudWatch Alarm
 
    aws cloudwatch describe-alarms \
      --alarm-name-prefix armageddon-lab-1c-lab-db-connection-failure
 
aws cloudwatch describe-alarms \
  --region us-west-2 \
  --alarm-name-prefix "armageddon-lab-1c-db-connection-failure"
 
 
Expected:
  Alarm present
  State transitions to ALARM during failure
 
![alt text](lab-1c-verification-of-cloudwatch-alarm.png)

7.7 Incident Recovery Verification
 
Note: you have to initialize the db first before doing the following
After restoring correct credentials or connectivity:
 
curl http://<EC2_PUBLIC_IP>/list. http://ec2-35-160-18-194.us-west-2.compute.amazonaws.com/
 
   curl http://ec2-35-160-18-194.us-west-2.compute.amazonaws.com//list.
 
Expected:
  Application resumes normal operation
  No redeployment required

![alt text](lab-1c-verification-of-incident-recovery.png)

Yes, recovery is complete
 
8. Incident-Response Focus (What This Lab Teaches)
During recovery, you must:
  Identify failure source via logs
  Retrieve correct values from:
    Parameter Store
    Secrets Manager
  Restore service using configuration — not guesswork
 
This mirrors real on-call workflows.
