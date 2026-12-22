# Lab 1b- - Deliverables

Outputs:

1. Expected Deliverables (What You Must Produce)

A. Configuration Artifacts

  Parameter Store entries for:

    DB endpoint

    DB port

    DB name

  Secrets Manager secret for:

    DB username/password

B. Observability

  Application logs visible in CloudWatch Logs

  Explicit log entries on DB connection failure

  CloudWatch Alarm configured on error count

C. Incident Response Proof

  Evidence of a simulated failure

  Evidence of alarm triggering

  Evidence of successful recovery using stored values

![alt text](<images/Screenshot 2026-02-17 at 2.44.38 PM.png>)

7. Technical Verification Using AWS CLI (Required)

You must verify everything via CLI — not screenshots alone. What? You think this is easy?


7.1 Verify Parameter Store Values

    aws ssm get-parameters \
      --names /lab/db/endpoint /lab/db/port /lab/db/name \
      --with-decryption

Expected:
  Parameter names returned
  Correct DB endpoint and port

aws ssm get-parameters \
  --names \
    /lab/rds/mysql/db-name-hkrvp \
    /lab/rds/mysql/host-hkrvp \
    /lab/rds/mysql/port-hkrvp \
  --with-decryption

![alt text](<images/Screenshot 2026-02-17 at 2.54.31 PM.png>)


  7.2 Verify Secrets Manager Value
  
      aws secretsmanager get-secret-value \
      --secret-id lab/rds/mysql

Expected:
  JSON output
  Fields: 
    username 
    password 
    host 
    port

    aws secretsmanager get-secret-value \
      --secret-id lab/rds/mysql-hkrvp

![


](<images/Screenshot 2026-02-17 at 2.57.54 PM.png>)

7.3 Verify EC2 Can Read Both Systems
From EC2:

    aws ssm get-parameter --name /lab/db/endpoint
    aws secretsmanager get-secret-value --secret-id lab/rds/mysql-q0sl1

Expected:
  Both commands succeed
  No AccessDeniedException
  

    aws ssm get-parameter --name /lab/rds/mysql/host-hkrvp
    aws secretsmanager get-secret-value --secret-id lab/rds/mysql-hkrvp

![alt text](<images/Screenshot 2026-02-17 at 3.03.14 PM.png>)

7.4 Verify CloudWatch Log Group Exists
    
    aws logs describe-log-groups \
      --log-group-name-prefix /aws/ec2/lab-rds-app

Expected:
  Log group present

![alt text](<images/Screenshot 2026-02-17 at 3.05.14 PM.png>)

7.5 Verify DB Failure Logs Appear
Simulate failure (examples):
  Stop RDS
  Change DB password in Secrets Manager without updating DB
  Block SG temporarily

Then check logs:

    aws logs filter-log-events \
      --log-group-name /aws/ec2/lab-rds-app \
      --filter-pattern "ERROR"

Expected:
  Explicit DB connection failure messages
  
![alt text](<images/Screenshot 2026-02-17 at 5.11.21 PM.png>)

7.6 Verify CloudWatch Alarm

    aws cloudwatch describe-alarms \
      --alarm-name-prefix lab-db-connection

aws cloudwatch describe-alarms \
  --alarm-name-prefix "alarm-lab" \
  --region us-west-2 \
  --query "MetricAlarms[].{Name:AlarmName,State:StateValue,Metric:MetricName,Namespace:Namespace}" \
  --output table


Expected:
  Alarm present
  State transitions to ALARM during failure

![alt text](<images/Screenshot 2026-02-17 at 5.16.33 PM.png>)

Failed due authentication failure

7.7 Incident Recovery Verification
After restoring correct credentials or connectivity:


    curl http://<EC2_PUBLIC_IP>/list

   curl http://ec2-35-85-38-172.us-west-2.compute.amazonaws.com/list

Expected:
  Application resumes normal operation
  No redeployment required

![alt text](<images/Screenshot 2026-02-17 at 5.23.33 PM.png>)

![alt text](<images/Screenshot 2026-02-17 at 5.28.04 PM.png>)

8. Incident-Response Focus (What This Lab Teaches)
During recovery, you must:
  Identify failure source via logs
  Retrieve correct values from:
    Parameter Store
    Secrets Manager
  Restore service using configuration — not guesswork

This mirrors real on-call workflows.


9. Common Failure Modes (And Why They Matter)
| Failure                    | Real-World Meaning        |
| -------------------------- | ------------------------- |
| Alarm never fires          | Poor observability        |
| Logs lack detail           | Weak incident diagnostics |
| EC2 can’t read parameters  | IAM misdesign             |
| Recovery requires redeploy | Fragile architecture      |

10. What Completing Lab 1b Proves
If you complete this lab, you can confidently say:
  “I can operate, monitor, and recover AWS workloads using proper secret management and observability.”

That is mid-level engineer capability, not entry-level.

11. Reflection Questions: Answer all of these
  A) Why might Parameter Store still exist alongside Secrets Manager?
  B) What breaks first during secret rotation?
  C) Why should alarms be based on symptoms instead of causes?  
  D) How does this lab reduce mean time to recovery (MTTR)?
  E) What would you automate next?


